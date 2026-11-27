"""
Level-2 entry point: how the GL Audit assistant (level 1), the scheduler and the platform call the
Check Runner. There is no chat memory and no AI routing here: the request is a ledger, a period, how
the run was started, who started it and optionally check codes. The only AI step is inside the run.

    invoke_agent({"ledger_id": 2021, "period_name": "OCT-26", "trigger_type": "ASSISTANT",
                  "started_by": "LPARK", "check_codes": ["CHK-06"]})
    invoke_agent("run CHK-06 CHK-07 for US Primary OCT-26")          # short text also works

Returns the platform shape {"Response", "Captions", "FollowUpQuestions"} plus RunId, Status, Summary.
When the platform's RunnableConfig template arrives, map ledger, period and user from
config["configurable"] (see run_from_config).
"""

from __future__ import annotations

import json
import re
from typing import Any, Dict, Optional, Union

import gl_check_runner_agent as settings
from gl_check_runner_agent import check_runner
from gl_check_runner_agent.schemas.run_input import RunRequest
from gl_check_runner_agent.tools import db, periods

_PERIOD = re.compile(r"\b((?:JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC|ADJ)-\d{2})\b", re.I)
_CHECK = re.compile(r"\bCHK-\d+\b", re.I)
_REFUSE = re.compile(r"\b(delete|drop|truncate|update|insert|remove|change|alter|post|approve)\b", re.I)


def _match_ledger(text: str) -> Optional[int]:
    m = re.search(r"\bledger\s*(?:id)?\s*[:#]?\s*(\d{1,10})\b", text, re.I)
    if m:
        return int(m.group(1))
    low = text.lower()
    best = None
    for l in periods.ledgers():
        if str(l["name"]).lower() in low and (best is None or len(l["name"]) > len(best["name"])):
            best = l
    return int(best["ledger_id"]) if best else None


def parse_request(text: str, user: Optional[str]) -> Union[RunRequest, str]:
    if _REFUSE.search(text) and not re.search(r"\b(run|check)\b", text, re.I):
        return "The Check Runner only runs checks and reads results. It does not change, post or delete anything."
    ledger_id = _match_ledger(text)
    pm = _PERIOD.search(text)
    if not ledger_id or not pm:
        missing = [x for x, ok in (("the ledger", ledger_id), ("the period (e.g. OCT-26)", pm)) if not ok]
        return "Which " + " and ".join(missing) + " should I run the checks for?"
    return RunRequest(ledger_id=ledger_id, period_name=pm.group(1), trigger_type="ASSISTANT",
                      started_by=(user or settings.DEFAULT_USER).upper(),
                      check_codes=[c.upper() for c in _CHECK.findall(text)] or None)


def _money(v: Any) -> str:
    try:
        return f"{float(v):,.2f}"
    except (TypeError, ValueError):
        return ""


def fmt_run(s: Dict[str, Any]) -> str:
    rid = s["run_id"]
    c = s.get("counts") or {}
    lines = [f"**Run {rid} · ledger {s.get('ledger_id')} · {s.get('period_name')} · {s.get('status')}**",
             f"{s.get('checks_run') or 0} checks · {c.get('exceptions', 0)} exceptions "
             f"({c.get('new', 0)} new, {c.get('open', 0)} still open, {c.get('cleared', 0)} cleared) · "
             f"{c.get('investigated', 0)} investigated, {c.get('skipped_unchanged', 0)} unchanged since the last run"
             + (f" · {s['seconds']} s" if s.get("seconds") is not None else "")]
    if s.get("timings"):
        from .check_runner import _secs
        lines += ["", "| Step | What it does | Work done | Time |", "|---|---|---:|---:|"]
        for t in s["timings"]:
            name = f"**{t['name']}**" if t["step"] == "total" else f"{t['step']}. {t['name']}"
            work = "" if t["step"] == "total" else _secs(t.get("work_s", t.get("time_s")))
            lines.append(f"| {name} | {t.get('about', '')} | {work} | {_secs(t.get('time_s'))} |")
        lines += ["", "_Work done = the step's time added up over every exception. Steps 3-6 run for all "
                  "exceptions at the same time, so Time is each step's share of that time._", ""]
    if s.get("sql_statuses_allowed") and "IN_TEST" in s["sql_statuses_allowed"]:
        lines.append("_Test run: stored SQL with status IN_TEST was allowed._")
    if s.get("checks_failed"):
        lines.append("Checks that failed: " + "; ".join(f"{k}: {v}" for k, v in s["checks_failed"].items()))
    rows = db.ro_rows(f"""
SELECT e.exception_id, e.check_code, e.exception_key, e.amount, e.run_state,
       a.causes_json, a.needs_investigation, a.claims_passed
FROM   {db.T('RAC_GL_AUDIT_EXCEPTIONS')} e
LEFT   JOIN (SELECT x.* FROM {db.T('RAC_GL_AUDIT_AI_ANSWERS')} x
              WHERE  x.run_id = :run_id
              AND    x.attempt_no = (SELECT MAX(y.attempt_no) FROM {db.T('RAC_GL_AUDIT_AI_ANSWERS')} y
                                     WHERE y.exception_id = x.exception_id)) a
       ON a.exception_id = e.exception_id
WHERE  e.run_id = :run_id AND e.run_state <> 'CLEARED'
ORDER  BY ABS(NVL(e.amount, 0)) DESC""", {"run_id": rid}, 25)
    if rows:
        lines += ["", "| Exception | Check | Key | Amount | State | Cause | Check of claims |", "|---|---|---|---:|---|---|---|"]
        for r in rows[:15]:
            try:
                causes = ", ".join(x.get("cause_code", "") for x in json.loads(r.get("causes_json") or "[]"))
            except ValueError:
                causes = ""
            flag = "needs a person" if r.get("needs_investigation") == "Y" else ("passed" if r.get("claims_passed") == "Y" else "")
            lines.append(f"| {r['exception_id']} | {r['check_code']} | {r['exception_key']} | {_money(r['amount'])} | "
                         f"{r['run_state']} | {causes} | {flag} |")
    if s.get("error_text"):
        lines.append(f"\nErrors: {s['error_text'][:600]}")
    return "\n".join(lines)


def invoke_agent(payload: Union[Dict[str, Any], str], thread_id: Optional[str] = None,
                 user: Optional[str] = None) -> Dict[str, Any]:
    if isinstance(payload, dict) and payload.get("ledger_id"):
        req = RunRequest(**{k: v for k, v in payload.items() if k in RunRequest.model_fields})
    else:
        text = payload.get("query") if isinstance(payload, dict) else str(payload)
        req = parse_request(text or "", user)
        if isinstance(req, str):
            return {"Response": req, "Captions": "", "FollowUpQuestions": [
                "Run all checks for US Primary OCT-26", "Run CHK-06 for ledger 2021 OCT-26"], "RunId": None,
                "Status": None, "thread_id": thread_id}
    s = check_runner.run_checks(req.ledger_id, req.period_name, req.trigger_type, req.started_by, req.check_codes)
    return {"Response": fmt_run(s), "Captions": f"Run {s['run_id']} {s.get('status')}",
            "FollowUpQuestions": ["Which exceptions need a person?", "Show the evidence for the biggest exception",
                                  f"Run again for {req.period_name}"],
            "RunId": s["run_id"], "Status": s.get("status"), "Summary": s, "thread_id": thread_id}


def run_from_config(config: Dict[str, Any]) -> Dict[str, Any]:
    """For the platform's RunnableConfig: ledger, period and user in config["configurable"]."""
    c = (config or {}).get("configurable") or {}
    return invoke_agent({"ledger_id": c.get("ledger_id"), "period_name": c.get("period_name"),
                         "trigger_type": c.get("trigger_type", "ASSISTANT"),
                         "started_by": c.get("user") or c.get("user_name") or settings.DEFAULT_USER,
                         "check_codes": c.get("check_codes")})


async def stream_agent_response(payload: Union[Dict[str, Any], str], thread_id: Optional[str] = None):
    """Platform streaming shape: progress lines, then the final answer."""
    import asyncio
    from gl_check_runner_agent.tools import events
    q: asyncio.Queue = asyncio.Queue()
    loop = asyncio.get_running_loop()

    def listen(rid, ev):
        loop.call_soon_threadsafe(q.put_nowait, {"progress": ev["message"]})

    events.add_listener(listen)
    try:
        task = loop.run_in_executor(None, invoke_agent, payload, thread_id, None)
        while not task.done():
            try:
                yield await asyncio.wait_for(q.get(), timeout=0.5)
            except asyncio.TimeoutError:
                continue
        yield {"final": await task}
    finally:
        events.remove_listener(listen)
