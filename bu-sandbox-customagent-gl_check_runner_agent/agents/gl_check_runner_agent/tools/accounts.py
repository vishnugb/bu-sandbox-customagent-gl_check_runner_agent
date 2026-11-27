"""
Account number of an exception = the full GL account combination of its CCID.

Oracle EBS: GL_CODE_COMBINATIONS_KFV.CONCATENATED_SEGMENTS (right delimiter, only the enabled segments).
Where that view is missing (the SQLite demo) the non-empty SEGMENT1..SEGMENT30 of GL_CODE_COMBINATIONS
are joined with '-'. Rows without a CCID fall back to company-account, the group value or the key.
"""

from __future__ import annotations

import logging
import re
import threading
from typing import Any, Dict, Iterable, List, Optional

from gl_check_runner_agent.tools import db

logger = logging.getLogger(__name__)
CHUNK = 500
_lock = threading.Lock()
_kfv: Optional[bool] = None
_cache: Dict[int, str] = {}


def _has_kfv() -> bool:
    global _kfv
    with _lock:
        if _kfv is None:
            try:
                db.ro_rows("SELECT concatenated_segments FROM gl_code_combinations_kfv WHERE 1 = 0", {}, 1)
                _kfv = True
            except Exception:  # noqa: BLE001
                _kfv = False
        return _kfv


def _seg_no(k: str) -> int:
    m = re.fullmatch(r"segment(\d+)", k)
    return int(m.group(1)) if m else 0


def by_ccid(ccids: Iterable[Any]) -> Dict[int, str]:
    """{ccid: '110-00-00000-000-2150-...'} for the given CCIDs (cached per process)."""
    ids: List[int] = []
    for v in ccids:
        try:
            if v not in (None, ""):
                ids.append(int(float(v)))
        except (TypeError, ValueError):
            continue
    ids = sorted(set(ids))
    out = {i: _cache[i] for i in ids if i in _cache}
    todo = [i for i in ids if i not in _cache]
    kfv = _has_kfv() if todo else False
    for n in range(0, len(todo), CHUNK):
        part = todo[n:n + CHUNK]
        ins = ", ".join(f":c{j}" for j in range(len(part)))
        binds = {f"c{j}": v for j, v in enumerate(part)}
        try:
            if kfv:
                rows = db.ro_rows(f"SELECT code_combination_id, concatenated_segments FROM gl_code_combinations_kfv "
                                  f"WHERE code_combination_id IN ({ins})", binds, len(part))
                got = {int(float(r["code_combination_id"])): r["concatenated_segments"] for r in rows}
            else:
                rows = db.ro_rows(f"SELECT * FROM gl_code_combinations WHERE code_combination_id IN ({ins})",
                                  binds, len(part))
                got = {}
                for r in rows:
                    segs = sorted((k for k in r if _seg_no(k)), key=_seg_no)
                    got[int(float(r["code_combination_id"]))] = "-".join(
                        str(r[k]) for k in segs if r[k] not in (None, ""))
        except Exception as e:  # noqa: BLE001
            logger.warning("account numbers not read: %s", e)
            continue
        for k, v in got.items():
            if v:
                _cache[k] = str(v)
                out[k] = str(v)
    return out


def fallback(e: Dict[str, Any]) -> str:
    if e.get("account"):
        return f"{e['company']}-{e['account']}" if e.get("company") else str(e["account"])
    return str(e.get("group_value") or e.get("item_ref") or e.get("exception_key") or "")


def fill(rows: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    """Adds account_number to each exception row."""
    names = by_ccid(r.get("ccid") for r in rows)
    for r in rows:
        c = r.get("ccid")
        try:
            r["account_number"] = names.get(int(float(c))) if c not in (None, "") else None
        except (TypeError, ValueError):
            r["account_number"] = None
        r["account_number"] = r["account_number"] or fallback(r)
    return rows
