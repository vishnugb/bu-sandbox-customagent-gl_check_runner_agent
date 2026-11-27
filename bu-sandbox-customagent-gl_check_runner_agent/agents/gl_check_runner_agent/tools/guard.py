"""
The query guard for the Investigator's extra read-only queries (step 8).

A query is accepted only when:
  * it is one SELECT / WITH statement with no write, DDL, PL/SQL or FOR UPDATE
  * every table or view it reads is in RAC_GL_AUDIT_APPROVED_OBJECTS (CTE names aside)
  * a table with a LEDGER_COLUMN is filtered by :p_ledger_id
  * it uses only the p_ bind values of this run and exception (no pasted literals needed)
  * it reads no password or credential columns
It runs as GLAUDIT_RO with EXTRA_QUERY_ROW_CAP rows and GUARD_TIMEOUT_SECONDS. Rejections are
logged as GUARD_REJECT; accepted results are saved with ORIGIN = EXTRA.
"""

from __future__ import annotations

import re
import time
from typing import Any, Dict, List, Optional, Tuple

from gl_check_runner_agent.tools import db
from gl_check_runner_agent.tools.config_loader import Config

_SECRET_COLS = re.compile(r"\b(ENCRYPTED_\w+|\w*PASSWORD\w*|SESSION_COOKIE\w*)\b", re.I)


def tables_in(sql: str) -> Tuple[List[str], Optional[str]]:
    try:
        import sqlglot
        from sqlglot import exp
        tree = sqlglot.parse_one(sql, read="oracle")
    except Exception as e:  # noqa: BLE001
        return [], f"could not parse the query ({str(e).splitlines()[0][:200]})"
    ctes = {c.alias_or_name.upper() for c in tree.find_all(exp.CTE)}
    out = []
    for t in tree.find_all(exp.Table):
        name = (t.name or "").upper()
        if not name or name in ctes or name == "DUAL":
            continue
        out.append(name)
    return sorted(set(out)), None


def check(sql: str, cfg: Config, available: Dict[str, Any]) -> Tuple[Optional[str], Dict[str, Any]]:
    """-> (rejection reason or None, binds to use)."""
    sql = (sql or "").strip().rstrip(";")
    problem = db.read_only_problem(sql)
    if problem:
        return problem, {}
    if _SECRET_COLS.search(db.strip_literals(sql)):
        return "reads a password or credential column", {}
    tables, err = tables_in(sql)
    if err:
        return err, {}
    if not tables:
        return "reads no table", {}
    bad = [t for t in tables if t not in cfg.approved_objects]
    if bad:
        return "not in RAC_GL_AUDIT_APPROVED_OBJECTS: " + ", ".join(bad), {}
    names = db.bind_names(sql)
    needs_ledger = [t for t in tables if cfg.approved_objects[t].get("ledger_column")]
    if needs_ledger and "p_ledger_id" not in names:
        return "must filter " + ", ".join(needs_ledger) + " by :p_ledger_id", {}
    not_p = [n for n in names if not n.startswith("p_")]
    if not_p:
        return "only p_ bind variables are allowed: " + ", ".join(":" + n for n in not_p), {}
    binds, missing = db.pick_binds(sql, available)
    if missing:
        return "unknown bind variable(s): " + ", ".join(":" + m for m in missing), {}
    return None, binds


def run(sql: str, binds: Dict[str, Any], cap: int, timeout: float) -> Tuple[List[Dict[str, Any]], int]:
    sql = sql.strip().rstrip(";")
    if db.backend() == "oracle":
        sql = f"SELECT * FROM (\n{sql}\n) WHERE ROWNUM <= {int(cap)}"
    t0 = time.time()
    rows, _ = db.ro_read(sql, binds, max_rows=cap, timeout_sec=timeout)
    return rows, int((time.time() - t0) * 1000)
