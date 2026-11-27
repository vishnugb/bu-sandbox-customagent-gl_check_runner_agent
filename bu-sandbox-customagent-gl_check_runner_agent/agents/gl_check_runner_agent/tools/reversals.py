"""
Reversal and child journals are not audit exceptions.

A journal whose GL_JE_HEADERS row has REVERSED_JE_HEADER_ID set (it reverses another journal) or
PARENT_JE_HEADER_ID set (it was generated from another journal, e.g. a reporting/secondary ledger copy)
is left out:

* the runner drops those check rows in step 3 (before the key, compare, evidence or AI steps), and
* the app, the exception list and the Excel export leave them out too (this also cleans runs saved
  before the filter existed).

Switch: RAC_GL_AUDIT_PARAMETERS.EXCLUDE_REVERSAL_JOURNALS (default Y).
Only rows with a JE_HEADER_ID are affected (journal and line shapes); account-level rows are kept.
"""

from __future__ import annotations

import logging
import threading
from typing import Any, Iterable, List, Optional, Set

from gl_check_runner_agent.tools import db

logger = logging.getLogger(__name__)

COLUMNS = ("parent_je_header_id", "reversed_je_header_id")
CHUNK = 500                      # IN-list size (Oracle allows 1000)

_lock = threading.Lock()
_cols: Optional[List[str]] = None


def columns() -> List[str]:
    """The two columns that exist in GL_JE_HEADERS here (probed once per process)."""
    global _cols
    with _lock:
        if _cols is None:
            found = []
            for c in COLUMNS:
                try:
                    db.ro_rows(f"SELECT {c} FROM gl_je_headers WHERE 1 = 0", {}, 1)
                    found.append(c)
                except Exception as e:  # noqa: BLE001
                    logger.warning("GL_JE_HEADERS.%s not readable, reversal filter will not use it: %s", c, e)
            _cols = found
        return list(_cols)


def is_on(value: Any) -> bool:
    return str(value if value is not None else "Y").strip().upper() in ("Y", "YES", "TRUE", "1")


def condition(alias: str = "h") -> str:
    """'(h.parent_je_header_id IS NOT NULL OR h.reversed_je_header_id IS NOT NULL)' or '' when no column."""
    cols = columns()
    return "(" + " OR ".join(f"{alias}.{c} IS NOT NULL" for c in cols) + ")" if cols else ""


def not_reversal_sql(je_col: str = "e.je_header_id") -> str:
    """AND fragment for a query on RAC_GL_AUDIT_EXCEPTIONS (or any table with a je_header_id column)."""
    cond = condition("rvh")
    if not cond:
        return ""
    return (f" AND NOT EXISTS (SELECT 1 FROM gl_je_headers rvh WHERE rvh.je_header_id = {je_col} AND {cond})")


def lookup_sql(n: int) -> str:
    binds = ", ".join(f":h{i}" for i in range(n))
    return f"SELECT h.je_header_id FROM gl_je_headers h WHERE h.je_header_id IN ({binds}) AND {condition('h')}"


def flagged(header_ids: Iterable[Any]) -> Set[int]:
    """The JE_HEADER_IDs (of those given) that are reversal or child journals."""
    ids: List[int] = []
    for v in header_ids:
        try:
            if v is not None and v != "":
                ids.append(int(float(v)))
        except (TypeError, ValueError):
            continue
    ids = sorted(set(ids))
    if not ids or not condition("h"):
        return set()
    out: Set[int] = set()
    for i in range(0, len(ids), CHUNK):
        part = ids[i:i + CHUNK]
        rows = db.ro_rows(lookup_sql(len(part)), {f"h{j}": v for j, v in enumerate(part)}, len(part))
        out.update(int(float(r["je_header_id"])) for r in rows)
    return out
