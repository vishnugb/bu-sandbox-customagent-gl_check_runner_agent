"""
The p_ bind values (setup package README, "Runtime contract"): worked out once per run from
GL_LEDGERS and GL_PERIOD_STATUSES (GLAUDIT_RO). Ledger ID is bound as a number and the period
name as text so the (ledger, period) indexes on GL_JE_HEADERS and GL_BALANCES are used.
"""

from __future__ import annotations

import datetime as _dt
from typing import Any, Dict, List, Optional

from gl_check_runner_agent.tools import db


class PeriodError(RuntimeError):
    pass


def _d(v: Any) -> Optional[_dt.date]:
    if v is None or isinstance(v, _dt.date) and not isinstance(v, _dt.datetime):
        return v
    if isinstance(v, _dt.datetime):
        return v.date()
    return _dt.date.fromisoformat(str(v)[:10])


def ledgers() -> List[Dict[str, Any]]:
    return db.ro_rows("SELECT ledger_id, name, currency_code, period_set_name, chart_of_accounts_id "
                      "FROM gl_ledgers ORDER BY name", {}, 1000)


def ledger(ledger_id: int) -> Dict[str, Any]:
    rows = db.ro_rows("SELECT ledger_id, name, currency_code, period_set_name, chart_of_accounts_id "
                      "FROM gl_ledgers WHERE ledger_id = :p_ledger_id", {"p_ledger_id": int(ledger_id)}, 1)
    if not rows:
        raise PeriodError(f"Ledger {ledger_id} not found in GL_LEDGERS")
    return rows[0]


def periods(ledger_id: int) -> List[Dict[str, Any]]:
    rows = db.ro_rows("""
SELECT period_name, start_date, end_date, effective_period_num, period_year, period_num,
       closing_status, adjustment_period_flag
FROM   gl_period_statuses
WHERE  application_id = 101 AND ledger_id = :p_ledger_id
ORDER  BY effective_period_num""", {"p_ledger_id": int(ledger_id)}, 5000)
    for r in rows:
        r["start_date"], r["end_date"] = _d(r["start_date"]), _d(r["end_date"])
        r["effective_period_num"] = int(r["effective_period_num"])
    return rows


def run_binds(ledger_id: int, period_name: str, window_days: int) -> Dict[str, Any]:
    """p_ values shared by every check of the run (dates as date objects)."""
    led = ledger(ledger_id)
    allp = periods(ledger_id)
    normal = [p for p in allp if (p.get("adjustment_period_flag") or "N") != "Y"]
    cur = next((p for p in allp if p["period_name"].upper() == period_name.upper()), None)
    if cur is None:
        raise PeriodError(f"Period {period_name} not found for ledger {ledger_id}")
    idx = next((i for i, p in enumerate(normal) if p["period_name"] == cur["period_name"]), None)
    prior = normal[idx - 1] if idx not in (None, 0) else None
    nxt = normal[idx + 1] if idx is not None and idx + 1 < len(normal) else None
    last_year = next((p for p in normal if p["period_year"] == cur["period_year"] - 1
                      and p["period_num"] == cur["period_num"]), None)
    return {
        "p_ledger_id": int(ledger_id),
        "p_ledger_currency": led["currency_code"],
        "p_period": cur["period_name"],
        "p_period_start": cur["start_date"],
        "p_period_end": cur["end_date"],
        "p_period_num": cur["effective_period_num"],
        "p_prior_period": prior["period_name"] if prior else None,
        "p_next_period": nxt["period_name"] if nxt else None,
        "p_next_period_start": nxt["start_date"] if nxt else (cur["end_date"] + _dt.timedelta(days=1)),
        "p_window_days": int(window_days),
        "_ledger_name": led["name"],
        "_closing_status": cur.get("closing_status"),
        "_same_period_last_year": last_year["period_name"] if last_year else None,
        "_periods": [(p["period_name"], p["start_date"], p["end_date"]) for p in normal],
    }


def check_binds(base: Dict[str, Any], check: Dict[str, Any], s_values: Dict[str, Any]) -> Dict[str, Any]:
    """Adds the per-check p_ values: p_check_code, p_tolerance, p_compare_period, p_aged_period."""
    b = {k: v for k, v in base.items() if not k.startswith("_")}
    b["p_check_code"] = check["check_code"]
    b["p_tolerance"] = check.get("tolerance_num", 0.0)
    compare = str(s_values.get("s_compare") or "LAST_PERIOD").upper()
    b["p_compare_period"] = base.get("_same_period_last_year") if compare == "SAME_PERIOD_LAST_YEAR" \
        else base.get("p_prior_period")
    if s_values.get("s_window_days") not in (None, ""):
        b["p_window_days"] = int(float(s_values["s_window_days"]))
    days = s_values.get("s_days")
    if days not in (None, ""):
        target = base["p_period_end"] - _dt.timedelta(days=int(float(days)))
        b["p_aged_period"] = next((n for n, s, e in base["_periods"] if s <= target <= e), None)
    return b
