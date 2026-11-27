"""
Step 6 — gather evidence for one exception.

The evidence list comes from RAC_GL_AUDIT_TYPE_EVIDENCE for the check's type and variant (SEQ order),
never worked out from SHAPE_EVIDENCE at run time. Each evidence variant runs its stored SQL (latest
runnable revision) with the run's p_ values, the per-exception p_ values from the check row
(p_ccid, p_je_header_id, p_group_value, p_item_id, p_account, p_company) and the check's s_ values.

  * same evidence code + variant + bind values in one run -> executed once (run cache)
  * rows up to the evidence ROW_CAP are saved in ROWS_JSON; above it a summary (SUMMARY_JSON).
    The full fetched rows stay in memory for signals and the claims check.
  * every executed query goes to the audit log with its row count
"""

from __future__ import annotations

import time
from collections import defaultdict
from typing import Any, Dict, List, Optional

from gl_check_runner_agent.tools import db, periods, writer
from gl_check_runner_agent.tools.config_loader import Config

AMOUNT_HINTS = ("accounted_dr", "accounted_cr", "amount", "net", "activity", "closing_balance", "cost",
                "total", "balance", "actual_amount", "budget_amount", "running_total_accounted_dr")
GROUP_HINTS = ("je_source", "preparer", "je_category", "part", "period_name", "other_account", "account",
               "transaction_type_code", "status_code", "event_type_code")


def exception_binds(rc, check: Dict[str, Any], info: Dict[str, Any]) -> Dict[str, Any]:
    row = info["row"]
    b = {**periods.check_binds(rc.base_binds, check, info["s_values"]), **info["s_values"]}
    b.update({
        "p_ccid": row.get("ccid"), "p_je_header_id": row.get("je_header_id"),
        "p_group_value": row.get("group_value"), "p_item_id": row.get("item_id"),
        "p_account": row.get("account"), "p_company": row.get("company"),
    })
    return b


def net_of(r: Dict[str, Any]) -> Optional[float]:
    if "accounted_dr" in r or "accounted_cr" in r:
        return float(r.get("accounted_dr") or 0) - float(r.get("accounted_cr") or 0)
    for k in ("amount", "net", "activity", "exception_amount"):
        if isinstance(r.get(k), (int, float)):
            return float(r[k])
    return None


def summarize(rows: List[Dict[str, Any]], kept: int) -> Dict[str, Any]:
    s: Dict[str, Any] = {"rows": len(rows), "rows_saved": min(kept, len(rows))}
    if not rows:
        return s
    cols = list(rows[0].keys())
    totals = {}
    for c in cols:
        if any(h == c or c.endswith(h) for h in AMOUNT_HINTS):
            vals = [r[c] for r in rows if isinstance(r.get(c), (int, float))]
            if vals:
                totals[c] = round(sum(vals), 2)
    if totals:
        s["totals"] = totals
    nets = [n for n in (net_of(r) for r in rows) if n is not None]
    if nets:
        s["net"] = round(sum(nets), 2)
    groups = {}
    for g in GROUP_HINTS:
        if g in cols:
            agg = defaultdict(lambda: [0, 0.0])
            for r in rows:
                a = agg[str(r.get(g))]
                a[0] += 1
                a[1] += net_of(r) or 0.0
            top = sorted(agg.items(), key=lambda kv: -abs(kv[1][1]))[:10]
            groups[g] = [{"value": k, "rows": v[0], "net": round(v[1], 2)} for k, v in top]
        if len(groups) >= 3:
            break
    if groups:
        s["by"] = groups
    return s


def _run(sql: str, binds: Dict[str, Any], fetch_max: int, timeout: float) -> Dict[str, Any]:
    t0 = time.time()
    try:
        rows, more = db.ro_read(sql, binds, max_rows=fetch_max, timeout_sec=timeout)
        return {"rows": rows, "more": more, "ms": int((time.time() - t0) * 1000), "error": None}
    except db.DBError as e:
        return {"rows": [], "more": False, "ms": int((time.time() - t0) * 1000), "error": str(e)[:1000]}


def gather(rc, cfg: Config, exc_id: int) -> Dict[str, Dict[str, Any]]:
    info = rc.exceptions[exc_id]
    check = cfg.checks[info["check_code"]]
    buf = rc.buffer(info["check_code"])
    binds = exception_binds(rc, check, info)
    fetch_max = max(cfg.pi("EVIDENCE_FETCH_MAX"), 1)
    timeout = float(cfg.pi("QUERY_TIMEOUT_SECONDS"))
    package: Dict[str, Dict[str, Any]] = {}
    for e in cfg.evidence_list(check):
        code, evar = e["evidence_code"], e["evidence_variant"]
        q = cfg.evidence_queries.get(code) or {}
        v = cfg.evidence_variants.get((code, evar))
        cap = int(q.get("row_cap") or cfg.pi("EVIDENCE_ROW_CAP"))
        ent: Dict[str, Any] = {"code": code, "variant": evar, "name": q.get("name") or code, "rows": [],
                               "row_count": 0, "truncated": False, "summary": {}, "status": "OK", "cap": cap}
        if not v:
            ent.update(status="SKIPPED", reason=f"no runnable revision of {code}/{evar}")
        elif q.get("status") == "RETIRED":
            ent.update(status="SKIPPED", reason=f"evidence {code} is RETIRED")
        else:
            used, missing = db.pick_binds(v["sql_text"], binds)
            empty = [k for k, val in used.items() if val is None and k in (
                "p_ccid", "p_je_header_id", "p_group_value", "p_item_id", "p_account", "p_next_period")]
            if missing or empty:
                ent.update(status="SKIPPED", reason="not available for this exception: "
                           + ", ".join(":" + m for m in (missing + empty)))
            else:
                key = (code, evar, v["revision_no"], tuple(sorted((k, str(val)) for k, val in used.items())))
                res, hit = rc.cached_query(key, lambda: _run(v["sql_text"], used, fetch_max, timeout))
                if not hit:
                    rc.bump("queries")
                    buf.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
                        "QUERY", "EXCEPTION", exc_id, v["sql_text"], len(res["rows"]),
                        {"run_id": rc.run_id, "evidence": code, "variant": evar, "revision": v["revision_no"],
                         "ms": res["ms"], "error": res["error"],
                         "binds": {k: (str(x) if x is not None else None) for k, x in used.items()}},
                        rc.started_by))
                if res["error"]:
                    ent.update(status="ERROR", reason=res["error"])
                else:
                    rows = res["rows"]
                    ent.update(rows=rows, row_count=len(rows), truncated=len(rows) > cap or res["more"],
                               summary=summarize(rows, cap), cache_hit=hit)
                    if res["more"]:
                        ent["summary"]["note"] = f"more than {fetch_max} rows; figures cover the first {fetch_max}"
        package[code] = ent
        buf.add("RAC_GL_AUDIT_EVIDENCE", {
            "EXCEPTION_ID": exc_id, "EVIDENCE_CODE": code, "VARIANT_KEY": evar, "ORIGIN": "STANDARD",
            "REASON": ent.get("reason"), "QUERY_TEXT": None,
            "ROW_COUNT": ent["row_count"] if ent["status"] == "OK" else None,
            "TRUNCATED_FLAG": "Y" if ent["truncated"] else "N",
            "ROWS_JSON": writer.jdump(ent["rows"][:cap]) if ent["status"] == "OK" else None,
            "SUMMARY_JSON": writer.jdump(ent["summary"] if ent["status"] == "OK"
                                         else {"status": ent["status"], "reason": ent.get("reason")}),
        })
    rc.evidence[exc_id] = package
    return package


def add_extra(rc, exc_id: int, label: str, reason: str, sql: str, rows: List[Dict[str, Any]], cap: int):
    """An accepted Investigator query: into the package (for claims) and RAC_GL_AUDIT_EVIDENCE (ORIGIN = EXTRA)."""
    info = rc.exceptions[exc_id]
    ent = {"code": label, "variant": None, "name": f"Extra query: {reason[:80]}", "rows": rows,
           "row_count": len(rows), "truncated": len(rows) >= cap, "summary": summarize(rows, cap),
           "status": "OK", "origin": "EXTRA", "sql": sql}
    rc.evidence.setdefault(exc_id, {})[label] = ent
    rc.buffer(info["check_code"]).add("RAC_GL_AUDIT_EVIDENCE", {
        "EXCEPTION_ID": exc_id, "EVIDENCE_CODE": "EXTRA", "VARIANT_KEY": label, "ORIGIN": "EXTRA",
        "REASON": reason, "QUERY_TEXT": sql, "ROW_COUNT": len(rows), "TRUNCATED_FLAG": "Y" if ent["truncated"] else "N",
        "ROWS_JSON": writer.jdump(rows), "SUMMARY_JSON": writer.jdump(ent["summary"]),
    })
    return ent
