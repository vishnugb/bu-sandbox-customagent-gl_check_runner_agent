"""
End-to-end tests on the SQLite demo (no Oracle, no AI keys). Run from the repo root:

    python -m pytest tests -q          (or)          python tests/test_demo_run.py

Covers: the 9-step run, one commit per check, NEW / OPEN / CLEARED, skip unchanged, the query guard,
claims that fail -> one retry -> AI_ANSWERS attempts 1 and 2, and PARTIAL when a check fails.
"""

import json
import os
import sqlite3
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
os.environ["DEMO_MODE"] = "true"
os.environ["LLM_PROVIDER"] = "none"
os.environ["DATA_DIR"] = tempfile.mkdtemp(prefix="glcr_test_")
sys.path.insert(0, str(ROOT / "agents"))

from gl_check_runner_agent import check_runner, model  # noqa: E402
from gl_check_runner_agent.tools import config_loader, db  # noqa: E402

LEDGER, PERIOD = 2021, "OCT-26"


def _audit_db():
    c = sqlite3.connect(db.demo_paths()[1])
    c.row_factory = sqlite3.Row
    return c


def _ebs_exec(sql):
    c = sqlite3.connect(db.demo_paths()[0])
    c.execute(sql)
    c.commit()


def test_1_first_run_finds_the_demo_exceptions():
    s = check_runner.run_checks(LEDGER, PERIOD, "RUN_NOW", "LPARK")
    assert s["status"] == "COMPLETE", s
    assert s["checks_run"] == 12 and s["exceptions_found"] == 17
    c = _audit_db()
    e = c.execute("SELECT * FROM RAC_GL_AUDIT_EXCEPTIONS WHERE run_id = ? AND check_code = 'CHK-06'", (s["run_id"],)).fetchone()
    assert e["EXCEPTION_KEY"] == "110-2150-12040" and abs(e["AMOUNT"] + 50150) < 0.01 and e["RUN_STATE"] == "NEW"
    sig = {r["SIGNAL_CODE"]: r["RESULT_VALUE"] for r in
           c.execute("SELECT * FROM RAC_GL_AUDIT_SIGNAL_RESULTS WHERE exception_id = ?", (e["EXCEPTION_ID"],))}
    assert sig["S1"] == "Partly" and sig["S2"] == "Yes" and sig["S8"] == "Yes" and sig["S9"] == "Yes"
    a = c.execute("SELECT * FROM RAC_GL_AUDIT_AI_ANSWERS WHERE exception_id = ?", (e["EXCEPTION_ID"],)).fetchone()
    assert a["CLAIMS_PASSED"] == "Y" and "C-TIM" in a["CAUSES_JSON"]
    ev = c.execute("SELECT COUNT(*) FROM RAC_GL_AUDIT_EVIDENCE WHERE exception_id = ? AND origin = 'STANDARD'",
                   (e["EXCEPTION_ID"],)).fetchone()[0]
    assert ev == 6                                   # B01/BASE: E1 E2 E3 E4 E5 E13
    acts = {r[0] for r in c.execute("SELECT action FROM RAC_GL_AUDIT_AUDIT_LOG")}
    assert {"RUN_START", "QUERY", "AI_ANSWER", "RUN_END"} <= acts
    snap = json.loads(c.execute("SELECT config_snapshot_json FROM RAC_GL_AUDIT_RUNS WHERE run_id = ?",
                                (s["run_id"],)).fetchone()[0])
    assert snap["sql_statuses_allowed"] == ["APPROVED", "IN_TEST"] and len(snap["checks_ok"]) == 12


def test_2_rerun_skips_unchanged():
    s = check_runner.run_checks(LEDGER, PERIOD, "SCHEDULE", "SCHEDULER")
    assert s["counts"]["open"] == 17 and s["counts"]["skipped_unchanged"] == 17 and s["counts"]["investigated"] == 0
    c = _audit_db()
    n = c.execute("SELECT COUNT(*) FROM RAC_GL_AUDIT_AI_ANSWERS WHERE run_id = ?", (s["run_id"],)).fetchone()[0]
    assert n == 17                                   # answers copied to the new exception ids


def test_3_cleared_and_changed():
    _ebs_exec("UPDATE gl_balances SET period_net_dr = period_net_dr - 8400 WHERE period_name = 'OCT-26' AND "
              "code_combination_id = (SELECT code_combination_id FROM gl_code_combinations WHERE segment1 = '130' "
              "AND segment5 = '2010' AND segment3 = '00000')")
    s = check_runner.run_checks(LEDGER, PERIOD, "RUN_NOW", "LPARK", ["CHK-04"])
    assert s["counts"]["cleared"] == 1 and s["exceptions_found"] == 0
    _ebs_exec("UPDATE gl_balances SET period_net_dr = period_net_dr + 8400 WHERE period_name = 'OCT-26' AND "
              "code_combination_id = (SELECT code_combination_id FROM gl_code_combinations WHERE segment1 = '130' "
              "AND segment5 = '2010' AND segment3 = '00000')")
    s = check_runner.run_checks(LEDGER, PERIOD, "RUN_NOW", "LPARK", ["CHK-04"])
    assert s["counts"]["new"] == 1                   # came back after being cleared -> NEW again


def test_4_ai_extra_queries_guard_and_one_retry():
    calls = []

    def fake(system, user, schema, temperature=0.1, timeout=90, trace_id=None):
        calls.append(user)
        if "Results of your extra queries" not in user and "previous answer" not in user:
            return {"extra_queries": [
                {"reason": "sources this period", "sql": "SELECT je_source, COUNT(*) AS n FROM gl_je_headers "
                 "WHERE ledger_id = :p_ledger_id AND period_name = :p_period GROUP BY je_source"},
                {"reason": "bad", "sql": "SELECT * FROM per_all_people_f"},
                {"reason": "worse", "sql": "DELETE FROM gl_je_lines"}],
                "causes": [], "fixes": [], "claims": [], "explanation": "", "needs_investigation": False}, \
                {"tokens_in": 100, "tokens_out": 10}
        good = "previous answer" in user
        return {"extra_queries": [], "needs_investigation": False,
                "causes": [{"cause_code": "C-TIM", "confidence": "HIGH", "why": "accrual reverses in NOV-26"}],
                "fixes": [{"fix_code": "EXPLAIN", "why": "timing"}],
                "explanation": "48,200.00 of the 50,150.00 is the payroll accrual that reverses on 1-Nov.",
                "claims": [{"kind": "AMOUNT", "source": "E1", "row": 1, "column": "accounted_cr",
                            "value": 48200 if good else 49999, "text": "accrual line"},
                           {"kind": "TOTAL", "source": "E1", "column": "net", "value": -1950,
                            "filter": {"je_source": "Manual"}, "text": "manual lines"},
                           {"kind": "SIGNAL", "source": "S1", "value": "Partly", "text": "partly reverses"}]}, \
            {"tokens_in": 1000, "tokens_out": 200}

    old = (model.llm_configured, model.chat_structured)
    model.llm_configured, model.chat_structured = (lambda: True), fake
    try:
        _ebs_exec("UPDATE gl_balances SET period_net_cr = period_net_cr + 0.5 WHERE period_name = 'OCT-26' AND "
                  "code_combination_id = (SELECT code_combination_id FROM gl_code_combinations WHERE segment1 = '110' "
                  "AND segment5 = '2150')")            # amount changes -> investigated again
        s = check_runner.run_checks(LEDGER, PERIOD, "ASSISTANT", "LPARK", ["CHK-06"])
    finally:
        model.llm_configured, model.chat_structured = old
    assert s["status"] == "COMPLETE", s
    c = _audit_db()
    eid = c.execute("SELECT exception_id FROM RAC_GL_AUDIT_EXCEPTIONS WHERE run_id = ?", (s["run_id"],)).fetchone()[0]
    att = c.execute("SELECT attempt_no, claims_passed, needs_investigation FROM RAC_GL_AUDIT_AI_ANSWERS "
                    "WHERE exception_id = ? ORDER BY attempt_no", (eid,)).fetchall()
    assert [tuple(a) for a in att] == [(1, "N", "N"), (2, "Y", "N")], [tuple(a) for a in att]
    extra = c.execute("SELECT COUNT(*) FROM RAC_GL_AUDIT_EVIDENCE WHERE exception_id = ? AND origin = 'EXTRA'", (eid,)).fetchone()[0]
    rej = c.execute("SELECT COUNT(*) FROM RAC_GL_AUDIT_AUDIT_LOG WHERE action = 'GUARD_REJECT' AND object_key = ?",
                    (str(eid),)).fetchone()[0]
    assert extra == 1 and rej == 2 and len(calls) == 3


def test_5_failed_check_gives_partial():
    cfg, _, _ = config_loader.load()
    real = cfg.variants[("B01", "BASE")]["sql_text"]
    cfg.variants[("B01", "BASE")]["sql_text"] = real.replace("gl_balances b", "gl_balances_missing b", 1)
    try:
        s = check_runner.run_checks(LEDGER, PERIOD, "RUN_NOW", "LPARK", ["CHK-06", "CHK-07"])
    finally:
        cfg.variants[("B01", "BASE")]["sql_text"] = real
    assert s["status"] == "PARTIAL" and "CHK-06" in s["checks_failed"] and s["checks_run"] == 2


def test_6_reversal_and_child_journals_are_left_out():
    """GL_JE_HEADERS.REVERSED_JE_HEADER_ID / PARENT_JE_HEADER_ID set -> no exception (runner and API)."""
    from fastapi.testclient import TestClient
    import gl_check_runner_agent as settings
    from gl_check_runner_agent.api import create_app
    settings.AGENT_API_KEY = ""                                   # a key in .env must not block the test client
    api = TestClient(create_app())
    before = check_runner.run_checks(LEDGER, PERIOD, "RUN_NOW", "LPARK", ["CHK-10", "CHK-14", "CHK-06"])
    assert before["exceptions_found"] == 5                      # CHK-10 x2 (JE 5415), CHK-14 x2 (JE 5418), CHK-06
    _ebs_exec("UPDATE gl_je_headers SET reversed_je_header_id = 1 WHERE je_header_id = 5418")
    _ebs_exec("UPDATE gl_je_headers SET parent_je_header_id = 1 WHERE je_header_id = 5415")
    try:
        assert api.get(f"/api/exceptions?run={before['run_id']}").json()["count"] == 1     # older run filtered by the API
        s = check_runner.run_checks(LEDGER, PERIOD, "RUN_NOW", "LPARK", ["CHK-10", "CHK-14", "CHK-06"])
        assert s["exceptions_found"] == 1 and s["counts"]["cleared"] == 4
        c = _audit_db()
        kept = {r[0] for r in c.execute("SELECT check_code FROM RAC_GL_AUDIT_EXCEPTIONS WHERE run_id = ? "
                                        "AND run_state <> 'CLEARED'", (s["run_id"],))}
        assert kept == {"CHK-06"}
        logged = c.execute("SELECT COUNT(*) FROM RAC_GL_AUDIT_AUDIT_LOG WHERE object_key LIKE ? "
                           "AND detail_json LIKE '%reversal / child journals%'", (f"{s['run_id']}:%",)).fetchone()[0]
        assert logged == 2
        x = api.get(f"/api/runs/{s['run_id']}/export.xlsx")
        assert x.status_code == 200 and x.content[:2] == b"PK"
    finally:
        _ebs_exec("UPDATE gl_je_headers SET reversed_je_header_id = NULL WHERE je_header_id = 5418")
        _ebs_exec("UPDATE gl_je_headers SET parent_je_header_id = NULL WHERE je_header_id = 5415")


if __name__ == "__main__":
    for name, fn in sorted(globals().items()):
        if name.startswith("test_") and callable(fn):
            fn()
            print("passed", name)
