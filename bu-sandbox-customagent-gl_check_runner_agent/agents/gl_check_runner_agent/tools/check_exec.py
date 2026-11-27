"""
Steps 3, 4 and 5 for one check.

3  Run TYPE_VARIANTS.SQL_TEXT with p_ledger_id, p_period, p_check_code ... plus the s_ values
   from CHECKS.SETTINGS_JSON (type defaults from TYPE_SETTINGS first). A "rules" list runs the query
   once per rule and merges the rows under one CHECK_CODE. Rows at or below CHECKS.TOLERANCE are dropped.
   Rows of a reversal or child journal (GL_JE_HEADERS.REVERSED_JE_HEADER_ID / PARENT_JE_HEADER_ID set)
   are dropped too (EXCLUDE_REVERSAL_JOURNALS = Y, see tools/reversals.py).
4  EXCEPTION_KEY from SHAPES.KEY_COLUMNS, built the same way every run. Compare with the last run:
   NEW or OPEN (+ FIRST_SEEN_RUN_ID); keys that went away are written as CLEARED.
5  RERUN_SKIP_UNCHANGED = Y and same key + same amount (+ same SQL revision) -> copy the earlier
   evidence, signal results and AI answer; no evidence queries, no AI call.
"""

from __future__ import annotations

import json
import time
from typing import Any, Dict, List, Optional, Tuple

from gl_check_runner_agent.tools import db, periods, reversals, writer
from gl_check_runner_agent.tools.config_loader import MEASURE_COLUMNS, Config


class CheckError(RuntimeError):
    pass


# Shapes whose rows are items with a status (amount often 0): the row itself is the finding, so
# the tolerance filter does not apply to them (M02/M03/S03 return exception_amount = 0).
NO_TOLERANCE_SHAPES = {"close", "slitem"}
ID_COLUMNS = ("ccid", "je_header_id", "je_line_num", "item_id")


def _bind_value(v: Any) -> Any:
    if isinstance(v, bool):
        return "Y" if v else "N"
    if isinstance(v, (list, tuple)):
        return ",".join(str(x) for x in v)          # list settings are comma-separated (SQL uses INSTR)
    if isinstance(v, dict):
        return json.dumps(v)
    return v


def s_values(cfg: Config, check: Dict[str, Any], rule: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
    out: Dict[str, Any] = {}
    for ts in cfg.type_settings.get(check["type_code"], []):
        if ts.get("default_value") not in (None, ""):
            out[ts["setting_key"].lower()] = ts["default_value"]
    for src in (check.get("settings") or {}, rule or {}):
        for k, v in src.items():
            if k in ("rules", "signal_params"):
                continue
            k2 = k.lower() if k.lower().startswith("s_") else "s_" + k.lower()
            out[k2] = _bind_value(v)
    return out


def rules_of(check: Dict[str, Any]) -> List[Optional[Dict[str, Any]]]:
    rules = (check.get("settings") or {}).get("rules")
    return list(rules) if isinstance(rules, list) and rules else [None]


def _num(v: Any) -> Optional[float]:
    try:
        return None if v is None or v == "" else float(v)
    except (TypeError, ValueError):
        return None


def build_key(shape_cols: List[str], row: Dict[str, Any], rule_no: Optional[int]) -> str:
    parts = []
    for c in shape_cols:
        if c in MEASURE_COLUMNS:
            continue
        v = row.get(c)
        if isinstance(v, float) and v.is_integer():
            v = int(v)
        parts.append("" if v is None else str(v))
    key = "-".join(parts)
    return f"{key}#R{rule_no}" if rule_no else key


def run_query(rc, cfg: Config, check: Dict[str, Any]) -> Tuple[List[Dict[str, Any]], Dict[str, Any]]:
    """Step 3 -> (rows above tolerance, stats). Raises CheckError for a failed check."""
    code = check["check_code"]
    problem = cfg.problems.get(code)
    if problem:
        raise CheckError(problem)
    variant = cfg.variant_of(check)
    sql = variant["sql_text"]
    cap = int(variant.get("row_cap") or cfg.pi("EVIDENCE_ROW_CAP"))
    timeout = float(variant.get("timeout_seconds") or cfg.pi("QUERY_TIMEOUT_SECONDS"))
    rules = rules_of(check)
    shape = cfg.shape_of(check)
    tol = float(check.get("tolerance_num") or 0.0)
    log = rc.buffer(code)
    rows_all: List[Dict[str, Any]] = []
    stats = {"rules": len(rules), "fetched": 0, "dropped_by_tolerance": 0, "dropped_reversal": 0,
             "truncated": False, "ms": 0}
    for i, rule in enumerate(rules, 1):
        sv = s_values(cfg, check, rule)
        binds = {**periods.check_binds(rc.base_binds, check, sv), **sv}
        used, missing = db.pick_binds(sql, binds)
        if missing:
            raise CheckError("missing value for " + ", ".join(":" + m for m in missing)
                             + (f" (rule {i})" if len(rules) > 1 else ""))
        empty = [k for k, v in used.items() if k.startswith("s_") and v in (None, "")]
        required = {t["setting_key"].lower() for t in cfg.type_settings.get(check["type_code"], [])
                    if t.get("required_flag") == "Y"}
        if any(k in required for k in empty):
            raise CheckError("required setting not filled: " + ", ".join(k for k in empty if k in required))
        t0 = time.time()
        try:
            rows, more = db.ro_read(sql, used, max_rows=cap, timeout_sec=timeout)
        except db.DBError as e:
            log.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
                "QUERY", "CHECK", f"{rc.run_id}:{code}", sql, None,
                {"run_id": rc.run_id, "rule": i if len(rules) > 1 else None, "error": str(e)[:1000]}, rc.started_by))
            raise CheckError(f"query failed: {e}") from e
        ms = int((time.time() - t0) * 1000)
        rc.bump("queries")
        stats["ms"] += ms
        stats["fetched"] += len(rows)
        stats["truncated"] |= more
        log.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
            "QUERY", "CHECK", f"{rc.run_id}:{code}", sql, len(rows),
            {"run_id": rc.run_id, "rule": i if len(rules) > 1 else None, "ms": ms, "row_cap": cap,
             "more_rows_than_cap": more, "type": check["type_code"], "variant": check["variant_key"],
             "revision": variant["revision_no"],
             "binds": {k: (str(v) if v is not None else None) for k, v in used.items()}}, rc.started_by))
        for r in rows:
            amt = _num(r.get("exception_amount"))
            if shape not in NO_TOLERANCE_SHAPES and amt is not None and abs(amt) <= tol:
                stats["dropped_by_tolerance"] += 1
                continue
            for c in ID_COLUMNS:
                if isinstance(r.get(c), float) and r[c].is_integer():
                    r[c] = int(r[c])
            r["_rule_no"] = i if len(rules) > 1 else None
            r["_s_values"] = sv
            rows_all.append(r)
    if reversals.is_on(cfg.p("EXCLUDE_REVERSAL_JOURNALS")):
        rows_all = drop_reversals(rc, check, rows_all, stats)
    return rows_all, stats


def drop_reversals(rc, check: Dict[str, Any], rows: List[Dict[str, Any]], stats: Dict[str, Any]) -> List[Dict[str, Any]]:
    """Leave out rows whose journal is a reversal or a child journal (one lookup per 500 headers)."""
    ids = {r.get("je_header_id") for r in rows if r.get("je_header_id") not in (None, "")}
    if not ids:
        return rows
    code = check["check_code"]
    t0 = time.time()
    try:
        bad = reversals.flagged(ids)
    except db.DBError as e:              # a failed lookup must not fail the check: keep the rows, log it
        rc.buffer(code).add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
            "WARNING", "CHECK", f"{rc.run_id}:{code}", None, None,
            {"run_id": rc.run_id, "message": f"reversal journal lookup failed, rows kept: {e}"[:1000]}, rc.started_by))
        return rows
    rc.bump("queries")
    kept = [r for r in rows if _i(r.get("je_header_id")) not in bad]
    stats["dropped_reversal"] = len(rows) - len(kept)
    rc.buffer(code).add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
        "QUERY", "CHECK", f"{rc.run_id}:{code}", reversals.lookup_sql(min(len(ids), reversals.CHUNK)), len(bad),
        {"run_id": rc.run_id, "purpose": "reversal / child journals left out", "ms": int((time.time() - t0) * 1000),
         "journals_checked": len(ids), "dropped_rows": stats["dropped_reversal"],
         "je_header_ids": sorted(bad)[:200]}, rc.started_by))
    return kept


def compare(rc, cfg: Config, check: Dict[str, Any], rows: List[Dict[str, Any]]):
    """Step 4 + 5 -> (exception rows, investigate ids, skip pairs (old_id, new_id), cleared rows)."""
    code = check["check_code"]
    shape = cfg.shape_of(check)
    variant = cfg.variant_of(check)
    cols = cfg.key_columns(shape)
    prev = (rc.history.last.get(code) if rc.history else None) or {}
    skip_on = cfg.p("RERUN_SKIP_UNCHANGED").upper() in ("Y", "YES", "TRUE")
    seen: Dict[str, Dict[str, Any]] = {}
    dups = 0
    for r in rows:
        key = build_key(cols, r, r.get("_rule_no"))
        if key in seen:
            dups += 1
            continue
        seen[key] = r
    if dups:
        rc.buffer(code).add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
            "WARNING", "CHECK", f"{rc.run_id}:{code}", None, dups,
            {"run_id": rc.run_id, "message": f"{dups} rows repeated an EXCEPTION_KEY and were not saved twice"}))

    ids = writer_ids(len(seen) + len([k for k in prev if k not in seen]))
    out, investigate, skip_pairs, cleared = [], [], [], []
    it = iter(ids)
    for key, r in seen.items():
        p = prev.get(key)
        amt = _num(r.get("exception_amount"))
        eid = next(it)
        row_json = {k: v for k, v in r.items() if not k.startswith("_")}
        if r.get("_rule_no"):
            row_json["rule_no"] = r["_rule_no"]
        exc = {
            "EXCEPTION_ID": eid, "RUN_ID": rc.run_id, "CHECK_CODE": code, "TYPE_CODE": check["type_code"],
            "VARIANT_KEY": check["variant_key"], "REVISION_NO": variant["revision_no"], "SHAPE_CODE": shape,
            "LEDGER_ID": rc.ledger_id, "PERIOD_NAME": rc.period_name, "EXCEPTION_KEY": key,
            "COMPANY": _s(r.get("company")), "ACCOUNT": _s(r.get("account")), "CCID": _i(r.get("ccid")),
            "JE_HEADER_ID": _i(r.get("je_header_id")), "JE_LINE_NUM": _i(r.get("je_line_num")),
            "GROUP_VALUE": _s(r.get("group_value")), "ITEM_ID": _i(r.get("item_id")),
            "ITEM_REF": _s(r.get("item_ref")), "AMOUNT": amt, "ROW_JSON": writer.jdump(row_json),
            "RUN_STATE": "OPEN" if p else "NEW",
            "FIRST_SEEN_RUN_ID": (int(p.get("first_seen_run_id") or p["run_id"]) if p else rc.run_id),
            "STATUS": "OPEN",
        }
        out.append(exc)
        unchanged = (p is not None and skip_on and p.get("has_answer")
                     and _same_amount(p.get("amount"), amt)
                     and int(p.get("revision_no") or 0) == int(variant["revision_no"])
                     and p.get("variant_key") == check["variant_key"])
        if unchanged:
            skip_pairs.append((int(p["exception_id"]), eid))
        else:
            investigate.append(eid)
            rc.exceptions[eid] = {"exception_id": eid, "check_code": code, "shape": shape, "key": key,
                                  "amount": amt, "row": row_json, "rule_no": r.get("_rule_no"),
                                  "s_values": r.get("_s_values") or {}, "previous": p}
    for key, p in prev.items():
        if key in seen:
            continue
        eid = next(it)
        cleared.append({
            "EXCEPTION_ID": eid, "RUN_ID": rc.run_id, "CHECK_CODE": code, "TYPE_CODE": check["type_code"],
            "VARIANT_KEY": check["variant_key"], "REVISION_NO": variant["revision_no"], "SHAPE_CODE": shape,
            "LEDGER_ID": rc.ledger_id, "PERIOD_NAME": rc.period_name, "EXCEPTION_KEY": key,
            "COMPANY": p.get("company"), "ACCOUNT": p.get("account"), "CCID": _i(p.get("ccid")),
            "JE_HEADER_ID": _i(p.get("je_header_id")), "JE_LINE_NUM": _i(p.get("je_line_num")),
            "GROUP_VALUE": p.get("group_value"), "ITEM_ID": _i(p.get("item_id")), "ITEM_REF": p.get("item_ref"),
            "AMOUNT": _num(p.get("amount")),
            "ROW_JSON": writer.jdump({"cleared": True, "last_seen_exception_id": int(p["exception_id"]),
                                      "last_seen_run_id": int(p["run_id"])}),
            "RUN_STATE": "CLEARED", "FIRST_SEEN_RUN_ID": _i(p.get("first_seen_run_id")) or _i(p.get("run_id")),
            "STATUS": "CLOSED",
        })
    return out, investigate, skip_pairs, cleared


def writer_ids(n: int) -> List[int]:
    """EXCEPTION_IDs in one call (they are needed before the exception subgraphs start)."""
    if n <= 0:
        return []
    with writer.transaction() as tx:
        return tx.ids("RAC_GL_AUDIT_EXCEPTIONS_S", n)


def _same_amount(a: Any, b: Any) -> bool:
    a, b = _num(a), _num(b)
    if a is None or b is None:
        return a is None and b is None
    return abs(a - b) < 0.005


def _s(v: Any) -> Optional[str]:
    if v is None:
        return None
    if isinstance(v, float) and v.is_integer():
        v = int(v)
    return str(v)


def _i(v: Any) -> Optional[int]:
    try:
        return None if v is None or v == "" else int(float(v))
    except (TypeError, ValueError):
        return None
