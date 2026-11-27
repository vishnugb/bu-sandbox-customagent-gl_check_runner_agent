"""
AI_BATCH_SIZE: several exceptions answered in one AI call. Checks that every exception still gets its own
saved answer, that an exception missing from a batch reply is asked alone, and that size 1 = one call each.
Run: python tests/test_zz_batching.py   or   pytest tests  (named zz so it runs after the demo tests)
"""
import os, re, sqlite3, sys, tempfile, threading
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
os.environ.setdefault("DEMO_MODE", "true")
os.environ.setdefault("LLM_PROVIDER", "none")
os.environ.setdefault("DATA_DIR", tempfile.mkdtemp(prefix="glcr_batch_"))
sys.path.insert(0, str(ROOT / "agents"))

from gl_check_runner_agent import check_runner, model  # noqa: E402
from gl_check_runner_agent.tools import db  # noqa: E402

_REAL = (model.llm_configured, model.chat_structured)


def teardown_function(_fn):
    model.llm_configured, model.chat_structured = _REAL          # leave the AI as other tests expect it


def _setup(batch_size):
    check_runner.run_checks(2021, "OCT-26", "RUN_NOW", "T")
    c = sqlite3.connect(db.demo_paths()[1])
    for k, v in (("RERUN_SKIP_UNCHANGED", "N"), ("CLAIM_RETRIES", "0"), ("EXTRA_QUERIES_MAX", "0")):
        c.execute("UPDATE RAC_GL_AUDIT_PARAMETERS SET PARAM_VALUE=?, LAST_UPDATE_DATE=CURRENT_TIMESTAMP WHERE PARAM_KEY=?", (v, k))
    c.execute("DELETE FROM RAC_GL_AUDIT_PARAMETERS WHERE PARAM_KEY='AI_BATCH_SIZE'")
    c.execute("INSERT INTO RAC_GL_AUDIT_PARAMETERS (PARAM_KEY,PARAM_VALUE,CREATED_BY,LAST_UPDATED_BY,LAST_UPDATE_DATE) "
              "VALUES ('AI_BATCH_SIZE',?,'T','T',CURRENT_TIMESTAMP)", (str(batch_size),))
    c.commit()
    return c


def _fake(calls, drop_first=False):
    lock = threading.Lock()
    one = lambda: {"extra_queries": [], "needs_investigation": False, "fixes": [], "explanation": "e",
                   "causes": [{"cause_code": "C-MAN", "confidence": "LOW", "why": "w"}],
                   "claims": [{"kind": "SIGNAL", "source": "S27", "value": "Yes"}]}

    def fake(system, user, schema, temperature=0.1, timeout=90, trace_id=None, max_tokens=None):
        ids = [int(x) for x in re.findall(r"=== EXCEPTION (\d+) ===", user)]
        with lock:
            calls.append(len(ids) or 1)
        if ids:
            keep = ids[1:] if drop_first else ids
            return {"answers": [{"exception_id": i, **one()} for i in keep]}, {"tokens_in": 100, "tokens_out": 50}
        return one(), {"tokens_in": 20, "tokens_out": 10}
    return fake


def _answers(c, run_id):
    return c.execute("SELECT COUNT(*), SUM(CASE WHEN tokens_in > 0 THEN 1 ELSE 0 END) FROM RAC_GL_AUDIT_AI_ANSWERS "
                     "WHERE run_id = ?", (run_id,)).fetchone()


def test_batches_of_five():
    c = _setup(5)
    calls = []
    model.llm_configured, model.chat_structured = (lambda: True), _fake(calls)
    s = check_runner.run_checks(2021, "OCT-26", "RUN_NOW", "T")
    n = s["exceptions_found"]
    assert s["status"] == "COMPLETE"
    assert len(calls) < n and max(calls) == 5, calls            # fewer calls than exceptions
    assert _answers(c, s["run_id"]) == (n, n)                     # every exception has its own AI answer


def test_missing_answer_is_asked_alone():
    c = _setup(5)
    calls = []
    model.llm_configured, model.chat_structured = (lambda: True), _fake(calls, drop_first=True)
    s = check_runner.run_checks(2021, "OCT-26", "RUN_NOW", "T")
    n = s["exceptions_found"]
    assert s["status"] == "COMPLETE" and _answers(c, s["run_id"]) == (n, n)


def test_batch_size_one_is_one_call_each():
    c = _setup(1)
    calls = []
    model.llm_configured, model.chat_structured = (lambda: True), _fake(calls)
    s = check_runner.run_checks(2021, "OCT-26", "RUN_NOW", "T")
    assert calls and set(calls) == {1} and len(calls) == s["exceptions_found"]


if __name__ == "__main__":
    test_batches_of_five(); test_missing_answer_is_asked_alone(); test_batch_size_one_is_one_call_each()
    print("batching: all tests passed")
