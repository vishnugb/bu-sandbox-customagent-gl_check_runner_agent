"""
The signals moved to RULE_JSON (sql/13_signal_rules.sql) must give the same answers as the Python
functions they replace. Thousands of random cases, then a full demo run with the rules switched on.
Run: python tests/test_signal_rules.py   or   pytest tests/test_signal_rules.py
"""
import datetime as dt
import json
import os
import random
import re
import sqlite3
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
os.environ.setdefault("DEMO_MODE", "true")
os.environ.setdefault("LLM_PROVIDER", "none")
os.environ.setdefault("DATA_DIR", tempfile.mkdtemp(prefix="glcr_rules_"))
sys.path.insert(0, str(ROOT / "agents"))

from gl_check_runner_agent.tools import signals as S  # noqa: E402

SQL = (ROOT / "sql" / "13_signal_rules.sql").read_text(encoding="utf-8")
RULES = {m.group(3): (json.loads(m.group(1)), m.group(2)) for m in re.finditer(
    r"RULE_JSON = '(.*?)',.*?WHERE SIGNAL_CODE = '(S\d+)';", SQL, re.S)
    for _ in [0]} if False else {}
for m in re.finditer(r"-- (S\d+) \(was (\w+)\)\s*UPDATE.*?RULE_JSON = '(.*?)',", SQL, re.S):
    RULES[m.group(1)] = (m.group(2), json.loads(m.group(3)))
PARAMS = {"S2": {"manual_sources": "Manual,Spreadsheet,ADI"}, "S7": {"round_to": 1000, "min_amount": 10000},
          "S8": {"days_allowed": 3}, "S9": {"share_pct": 80}, "S11": {}, "S15": {"share_pct": 80},
          "S18": {"match_pct": 1}, "S19": {"match_pct": 1}, "S23": {}, "S27": {}, "S30": {"limit": 50000, "band_pct": 5}}


def _row(r):
    dr = r.choice([0, 0, 1000, 2500.5, 10000, 48200, 50000, 123456.78])
    cr = r.choice([0, 0, 1000, 20000, 47999.99, 50150])
    return {"je_source": r.choice(["Manual", "manual", "Payables", "Spreadsheet", "ADI", None, "Receivables"]),
            "accounted_dr": dr, "accounted_cr": cr, "journal": r.choice(["J1", "J2", None]),
            "posted_date": r.choice([None, "2026-10-30", "2026-11-03", "2026-11-04", "2026-11-05 10:00:00", "2026-12-01"]),
            "preparer": r.choice(["LPARK", "lpark", "Siya", None]),
            "approval_attribute": r.choice(["LPARK", "BOB", None, ""]),
            "part": r.choice(["Manual or other", "Subledger", "manual or other"]),
            "amount": r.choice([100.0, -2500, 50150, 0]),
            "gl_transfer_status_code": r.choice(["Y", "N", None, "E"]),
            "encoded_msg": r.choice([None, "", "XLA_ERROR"]), "message_number": r.choice([None, 0, 95311]),
            "process_status_code": r.choice(["P", "E", "I", "e", None])}


def _ctx(r):
    shape = r.choice(["acct", "line", "group", "sldiff", "slitem", "close"])
    ev = {}
    for code in ("E1", "E6", "E7", "E8", "E9", "E11"):
        k = r.random()
        if k < 0.25:
            continue                                   # not gathered
        if k < 0.32:
            ev[code] = {"status": "ERROR", "rows": []}
        else:
            ev[code] = {"status": "OK", "rows": [_row(r) for _ in range(r.choice([0, 1, 2, 4]))]}
    row = {"status": r.choice(["OPEN", "ok", "E", None, "Failed"]), "account": "2150"}
    info = {"row": row, "amount": r.choice([50150, -50150, 48000, 49000, 47400, 10000, 0, None, -2500]),
            "shape": shape, "check_code": "CHK-X", "key": "k", "s_values": {}}
    binds = {"p_period_end": r.choice([dt.date(2026, 10, 31), "2026-10-31", None])}
    check = {"severity": r.choice(["HIGH", "MEDIUM", "high"])}
    return S.Ctx(info, ev, binds, None, check)


def test_rules_match_python_functions():
    assert len(RULES) == 11, RULES.keys()
    r = random.Random(7)
    diffs = []
    for _ in range(4000):
        ctx = _ctx(r)
        for code, (fn, rule) in RULES.items():
            assert not S.validate_rule(rule), (code, S.validate_rule(rule))
            want = S.REGISTRY[fn](ctx, dict(PARAMS[code]))
            got = S.generic_rule(ctx, {**PARAMS[code], "_rule": rule})
            for k in ("value", "amount", "ref"):
                if want[k] != got[k]:
                    diffs.append((code, k, want, got))
    assert not diffs, f"{len(diffs)} differences, first: {diffs[:3]}"


def test_bad_rules_are_reported():
    assert S.validate_rule({"type": "magic"})
    assert S.validate_rule({"type": "any_match", "where": [{"col": "x", "op": "like", "value": 1}]})
    assert S.validate_rule({"type": "field_check", "where": [{"col": "x", "op": "gt", "value": {"calc": "__import__('os')"}}]})
    assert not S.validate_rule(RULES["S30"][1])


def test_demo_run_with_rules_gives_same_signals():
    from gl_check_runner_agent import check_runner
    from gl_check_runner_agent.tools import config_loader, db
    s1 = check_runner.run_checks(2021, "OCT-26", "RUN_NOW", "T")
    c = sqlite3.connect(db.demo_paths()[1])
    for st in re.findall(r"UPDATE RAC_GL_AUDIT_SIGNALS.*?;", SQL.split("COMMIT;")[0], re.S):
        c.execute(st.rstrip(";").replace("SYSDATE", "CURRENT_TIMESTAMP"))
    c.execute("UPDATE RAC_GL_AUDIT_PARAMETERS SET PARAM_VALUE = 'N' WHERE PARAM_KEY = 'RERUN_SKIP_UNCHANGED'")
    c.commit()
    s2 = check_runner.run_checks(2021, "OCT-26", "RUN_NOW", "T")
    assert s2["status"] == "COMPLETE", s2
    q = ("SELECT e.check_code || '|' || e.exception_key || '|' || r.signal_code, r.result_value, r.result_amount, "
         "r.ref_text FROM RAC_GL_AUDIT_SIGNAL_RESULTS r, RAC_GL_AUDIT_EXCEPTIONS e "
         "WHERE r.exception_id = e.exception_id AND e.run_id = ?")
    a = {k: v for k, *v in c.execute(q, (s1["run_id"],))}
    b = {k: v for k, *v in c.execute(q, (s2["run_id"],))}
    assert a and a == b
    fn = {r[0]: r[1] for r in c.execute("SELECT signal_code, python_function FROM RAC_GL_AUDIT_SIGNALS")}
    assert fn["S2"] == "generic_rule" and fn["S1"] == "s01_reverses_next_period"


if __name__ == "__main__":
    test_rules_match_python_functions(); test_bad_rules_are_reported(); test_demo_run_with_rules_gives_same_signals()
    print("signal rules: all tests passed")
