"""
Earlier runs, loaded ONCE in step 2 (GLAUDIT_RO):

  * last[check][key]   the exception in the last run for this ledger and period in which the check
                       ran successfully -> NEW / OPEN / CLEARED and "skip unchanged"
  * prior[check][key]  the last run of the prior period -> signal S21 (same difference last period)

S24 (flagged in the last run too) also reads `last`.
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional

from gl_check_runner_agent.tools import db


@dataclass
class History:
    last: Dict[str, Dict[str, Dict[str, Any]]] = field(default_factory=dict)
    last_run_of_check: Dict[str, int] = field(default_factory=dict)
    prior: Dict[str, Dict[str, Dict[str, Any]]] = field(default_factory=dict)
    prior_run_id: Optional[int] = None
    runs_seen: List[int] = field(default_factory=list)


def _in_list(name: str, values: List[Any]):
    marks = ", ".join(f":{name}{i}" for i in range(len(values)))
    return marks, {f"{name}{i}": v for i, v in enumerate(values)}


def _ok_checks(row: Dict[str, Any]) -> Optional[set]:
    try:
        snap = json.loads(row.get("config_snapshot_json") or "{}")
    except ValueError:
        return set()
    if "checks_ok" in snap:
        return set(snap["checks_ok"])
    if row.get("status") == "COMPLETE":
        return {c.get("check_code") for c in snap.get("checks", [])}
    return set()


def load(run_id: int, ledger_id: int, period_name: str, prior_period: Optional[str],
         check_codes: List[str]) -> History:
    h = History()
    runs = db.ro_rows(f"""
SELECT run_id, status, config_snapshot_json
FROM   {db.T('RAC_GL_AUDIT_RUNS')}
WHERE  ledger_id = :p_ledger_id AND period_name = :p_period AND run_id < :run_id
AND    status IN ('COMPLETE', 'PARTIAL')
ORDER  BY run_id DESC""", {"p_ledger_id": ledger_id, "p_period": period_name, "run_id": run_id}, max_rows=10)
    pending = set(check_codes)
    for r in runs:
        ok = _ok_checks(r)
        for c in list(pending):
            if c in ok:
                h.last_run_of_check[c] = int(r["run_id"])
                pending.discard(c)
        if not pending:
            break
    h.runs_seen = sorted(set(h.last_run_of_check.values()))
    if h.runs_seen:
        marks, binds = _in_list("r", h.runs_seen)
        rows = db.ro_rows(f"""
SELECT e.exception_id, e.run_id, e.check_code, e.exception_key, e.amount, e.first_seen_run_id,
       e.revision_no, e.variant_key, e.run_state, e.company, e.account, e.ccid, e.je_header_id,
       e.je_line_num, e.group_value, e.item_id, e.item_ref
FROM   {db.T('RAC_GL_AUDIT_EXCEPTIONS')} e
WHERE  e.run_id IN ({marks}) AND e.run_state <> 'CLEARED'""", binds, max_rows=500000, timeout_sec=120)
        # Reuse an earlier answer only if the AI really wrote it (tokens > 0). A rules answer given because
        # the AI was off or failing is not reused while an AI is configured: that exception is asked again.
        from gl_check_runner_agent import model as _model
        ai_only = " AND NVL(tokens_in, 0) > 0" if _model.llm_configured() else ""
        answered = {int(a["exception_id"]) for a in db.ro_rows(
            f"SELECT DISTINCT exception_id FROM {db.T('RAC_GL_AUDIT_AI_ANSWERS')} WHERE run_id IN ({marks}){ai_only}",
            binds, max_rows=500000, timeout_sec=120)}
        for e in rows:
            if h.last_run_of_check.get(e["check_code"]) != int(e["run_id"]):
                continue
            e["exception_id"] = int(e["exception_id"])
            e["has_answer"] = e["exception_id"] in answered
            h.last.setdefault(e["check_code"], {})[e["exception_key"]] = e
    if prior_period:
        pr = db.ro_rows(f"""
SELECT run_id FROM {db.T('RAC_GL_AUDIT_RUNS')}
WHERE  ledger_id = :p_ledger_id AND period_name = :p_period AND status IN ('COMPLETE', 'PARTIAL')
ORDER  BY run_id DESC""", {"p_ledger_id": ledger_id, "p_period": prior_period}, max_rows=1)
        if pr:
            h.prior_run_id = int(pr[0]["run_id"])
            for e in db.ro_rows(f"""
SELECT check_code, exception_key, amount FROM {db.T('RAC_GL_AUDIT_EXCEPTIONS')}
WHERE  run_id = :run_id AND run_state <> 'CLEARED'""", {"run_id": h.prior_run_id}, max_rows=500000):
                h.prior.setdefault(e["check_code"], {})[e["exception_key"]] = e
    return h
