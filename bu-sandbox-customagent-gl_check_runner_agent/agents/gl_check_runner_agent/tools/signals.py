"""
Step 7 — signals: simple clues worked out in Python from the evidence rows already in memory.
No database queries here. RUN_HISTORY signals (S21, S24) read the history loaded in step 2.

Every RAC_GL_AUDIT_SIGNALS.PYTHON_FUNCTION must be in REGISTRY (checked at the start of the run).
PYTHON_FUNCTION = generic_rule means the logic is in RAC_GL_AUDIT_SIGNALS.RULE_JSON (see generic_rule below).
A function returns {"value", "amount", "ref", "detail"}:
  value  : Yes / No / Unknown / Scheduled / Partly / Same / Different (RESULT_VALUE)
  amount : the amount behind the clue (RESULT_AMOUNT), or None
  ref    : where it comes from, e.g. "E1 row 3" (REF_TEXT) — the AI must cite these
"""

from __future__ import annotations

import datetime as _dt
from typing import Any, Callable, Dict, List, Optional

from gl_check_runner_agent.tools.evidence import net_of

REGISTRY: Dict[str, Callable[["Ctx", Dict[str, Any]], Dict[str, Any]]] = {}


def signal(name: str):
    def deco(fn):
        REGISTRY[name] = fn
        return fn
    return deco


class Ctx:
    def __init__(self, info: Dict[str, Any], package: Dict[str, Dict[str, Any]], binds: Dict[str, Any],
                 history, check: Dict[str, Any]):
        self.info, self.ev, self.binds, self.history, self.check = info, package, binds, history, check
        self.row = info["row"]
        self.amount = info.get("amount")
        self.shape = info["shape"]

    def rows(self, code: str) -> Optional[List[Dict[str, Any]]]:
        e = self.ev.get(code)
        if not e or e.get("status") != "OK":
            return None
        return e["rows"]


def R(value: str, amount: Optional[float] = None, ref: Optional[str] = None, **detail) -> Dict[str, Any]:
    return {"value": value, "amount": None if amount is None else round(float(amount), 2), "ref": ref,
            "detail": detail or None}


def unknown(why: str) -> Dict[str, Any]:
    return R("Unknown", None, None, reason=why)


def _f(v: Any, d: float = 0.0) -> float:
    try:
        return float(v)
    except (TypeError, ValueError):
        return d


def _date(v: Any) -> Optional[_dt.datetime]:
    if v is None:
        return None
    if isinstance(v, _dt.datetime):
        return v
    if isinstance(v, _dt.date):
        return _dt.datetime(v.year, v.month, v.day)
    s = str(v)
    for fmt in ("%Y-%m-%d %H:%M:%S", "%Y-%m-%dT%H:%M:%S", "%Y-%m-%d"):
        try:
            return _dt.datetime.strptime(s[:19] if "%H" in fmt else s[:10], fmt)
        except ValueError:
            continue
    return None


def _csv(v: Any) -> List[str]:
    return [x.strip() for x in str(v or "").split(",") if x.strip()]


def _close(a: float, b: float, pct: float) -> bool:
    return abs(abs(a) - abs(b)) <= max(abs(b) * pct / 100.0, 0.01)


def _rows_ref(code: str, idx: List[int], limit: int = 6) -> str:
    shown = ", ".join(str(i + 1) for i in idx[:limit])
    more = f" (+{len(idx) - limit})" if len(idx) > limit else ""
    return f"{code} row{'s' if len(idx) > 1 else ''} {shown}{more}"


def _lines(ctx: Ctx):
    """Period lines for this exception: E1 for account shapes, E6 (whole journal) for line shapes."""
    if ctx.shape == "line" and ctx.rows("E6") is not None:
        return "E6", ctx.rows("E6")
    return "E1", ctx.rows("E1")


# ── S1 ─────────────────────────────────────────────────────────────────────
@signal("s01_reverses_next_period")
def s01(ctx: Ctx, p):
    amt = _f(ctx.amount)
    pct = _f(p.get("match_pct"), 1)
    nxt = ctx.binds.get("p_next_period")
    e1 = ctx.rows("E1")
    if e1 is not None and nxt:
        idx = [i for i, r in enumerate(e1) if str(r.get("accrual_rev_flag") or "").upper() == "Y"
               and str(r.get("accrual_rev_period_name") or "").upper() == str(nxt).upper()]
        sched = sum(net_of(e1[i]) or 0 for i in idx)
        if idx and abs(sched) > 0.005:
            share = abs(sched) / abs(amt) * 100 if amt else 0
            return R("Scheduled" if _close(sched, amt, pct) else "Partly", sched, _rows_ref("E1", idx),
                     reversal_period=nxt, share_pct=round(share, 1), lines=len(idx))
    e3 = ctx.rows("E3")
    if e3 is None:
        return unknown("next-period lines (E3) not gathered")
    idx = [i for i, r in enumerate(e3) if (net_of(r) or 0) * amt < 0]
    rev = sum(net_of(e3[i]) or 0 for i in idx)
    if not idx:
        return R("No", 0, "E3", window_days=ctx.binds.get("p_window_days"))
    return R("Yes" if _close(rev, amt, pct) else "Partly", rev, _rows_ref("E3", idx),
             next_period=nxt, window_days=ctx.binds.get("p_window_days"))


@signal("s02_manual_journal")
def s02(ctx: Ctx, p):
    manual = {s.upper() for s in _csv(p.get("manual_sources"))}
    code, rows = _lines(ctx)
    if rows is None:
        return unknown(f"{code} not gathered")
    if code == "E6":
        src = str(rows[0].get("je_source") or "") if rows else ""
        return R("Yes" if src.upper() in manual else "No", ctx.amount, "E6 row 1", source=src)
    idx = [i for i, r in enumerate(rows) if str(r.get("je_source") or "").upper() in manual]
    amt = sum(net_of(rows[i]) or 0 for i in idx)
    return R("Yes" if idx else "No", amt if idx else 0, _rows_ref(code, idx) if idx else code, lines=len(idx))


def _history_counts(rows: List[Dict[str, Any]], col: str) -> Dict[str, set]:
    seen: Dict[str, set] = {}
    for r in rows:
        seen.setdefault(str(r.get(col) or ""), set()).add(r.get("period_name"))
    return seen


def _unusual(ctx: Ctx, p, col_now: str, col_hist: str):
    code, rows = _lines(ctx)
    hist = ctx.rows("E2")
    if rows is None or hist is None:
        return unknown("needs period lines and look-back lines (E2)")
    seen = _history_counts(hist, col_hist)
    minp = int(_f(p.get("min_periods"), 2))
    idx = [i for i, r in enumerate(rows) if len(seen.get(str(r.get(col_now) or ""), set())) < minp]
    vals = sorted({str(rows[i].get(col_now)) for i in idx})
    amt = sum(net_of(rows[i]) or 0 for i in idx)
    return R("Yes" if idx else "No", amt if idx else 0, _rows_ref(code, idx) if idx else "E2",
             values=vals[:10], min_periods=minp)


@signal("s03_unusual_preparer")
def s03(ctx, p):
    return _unusual(ctx, p, "preparer", "preparer")


@signal("s04_unusual_source")
def s04(ctx, p):
    return _unusual(ctx, p, "je_source", "je_source")


@signal("s05_unusual_offset")
def s05(ctx, p):
    e4 = ctx.rows("E4")
    if e4 is None:
        return unknown("offset accounts (E4) not gathered")
    by: Dict[str, float] = {}
    for r in e4:
        by[str(r.get("other_account"))] = by.get(str(r.get("other_account")), 0) + (net_of(r) or 0)
    top = sorted(by.items(), key=lambda kv: -abs(kv[1]))[:5]
    return R("Unknown", top[0][1] if top else None, "E4",
             reason="E2 holds no offset history, so 'unusual' cannot be proved",
             main_offsets=[{"account": a, "net": round(v, 2)} for a, v in top])


@signal("s06_repeats_monthly")
def s06(ctx, p):
    e5 = ctx.rows("E5")
    if not e5:
        return unknown("balance trend (E5) not gathered")
    cur = next((r for r in e5 if r.get("period_name") == ctx.binds.get("p_period")), e5[-1])
    earlier = [r for r in e5 if _f(r.get("effective_period_num")) < _f(cur.get("effective_period_num"))]
    minp = int(_f(p.get("min_periods"), 3))
    last = earlier[-minp:]
    pct = _f(p.get("match_pct"), 5)
    act = _f(cur.get("activity"))
    same = [r for r in last if abs(act) > 0.005 and _close(_f(r.get("activity")), act, pct)]
    return R("Yes" if len(last) >= minp and len(same) == len(last) else "No", act, "E5",
             periods_matching=len(same), periods_checked=len(last))


@signal("s07_round_amount")
def s07(ctx, p):
    step = _f(p.get("round_to"), 1000) or 1000
    mn = _f(p.get("min_amount"), 10000)
    if ctx.shape == "line":
        a = abs(_f(ctx.amount))
        ok = a >= mn and abs(a / step - round(a / step)) < 1e-9
        return R("Yes" if ok else "No", ctx.amount, "exception row")
    code, rows = _lines(ctx)
    if rows is None:
        return unknown(f"{code} not gathered")
    idx = []
    for i, r in enumerate(rows):
        a = max(_f(r.get("accounted_dr")), _f(r.get("accounted_cr")))
        if a >= mn and abs(a / step - round(a / step)) < 1e-9:
            idx.append(i)
    return R("Yes" if idx else "No", sum(net_of(rows[i]) or 0 for i in idx) if idx else 0,
             _rows_ref(code, idx) if idx else code, lines=len(idx))


@signal("s08_posted_late")
def s08(ctx, p):
    code, rows = _lines(ctx)
    if rows is None:
        return unknown(f"{code} not gathered")
    end = _date(ctx.binds.get("p_period_end"))
    if end is None:
        return unknown("period end date unknown")
    limit = end + _dt.timedelta(days=int(_f(p.get("days_allowed"), 3)) + 1)
    idx = [i for i, r in enumerate(rows) if _date(r.get("posted_date")) and _date(r.get("posted_date")) >= limit]
    return R("Yes" if idx else "No", sum(net_of(rows[i]) or 0 for i in idx) if idx else 0,
             _rows_ref(code, idx) if idx else code, lines=len(idx), allowed_until=limit.date().isoformat())


@signal("s09_one_line_explains")
def s09(ctx, p):
    e1 = ctx.rows("E1")
    if not e1 or not ctx.amount:
        return unknown("period lines (E1) not gathered")
    i, r = max(enumerate(e1), key=lambda ir: abs(net_of(ir[1]) or 0))
    n = net_of(r) or 0
    share = abs(n) / abs(_f(ctx.amount)) * 100
    return R("Yes" if share >= _f(p.get("share_pct"), 80) else "No", n, f"E1 row {i + 1}",
             share_pct=round(share, 1), journal=r.get("journal"))


def _prior_zero(rows, period):
    cur = next((r for r in rows if r.get("period_name") == period), None)
    if cur is None:
        return None
    earlier = [r for r in rows if _f(r.get("effective_period_num")) < _f(cur.get("effective_period_num"))]
    if not earlier:
        return True
    return abs(_f(earlier[-1].get("closing_balance"))) < 0.005


@signal("s10_new_this_period")
def s10(ctx, p):
    e5 = ctx.rows("E5")
    if not e5:
        return unknown("balance trend (E5) not gathered")
    z = _prior_zero(e5, ctx.binds.get("p_period"))
    return unknown("current period missing from E5") if z is None else R("Yes" if z else "No", ctx.amount, "E5")


@signal("s11_same_preparer_approver")
def s11(ctx, p):
    e6 = ctx.rows("E6")
    if not e6:
        return unknown("whole journal (E6) not gathered")
    prep, appr = e6[0].get("preparer"), e6[0].get("approval_attribute")
    if not appr:
        return unknown("no approver name on the journal (approval field empty)")
    return R("Yes" if str(prep).upper() == str(appr).upper() else "No", None, "E6 row 1", preparer=prep, approver=appr)


@signal("s12_unusual_pairing")
def s12(ctx, p):
    e6 = ctx.rows("E6")
    if not e6:
        return unknown("whole journal (E6) not gathered")
    me = str(ctx.row.get("account"))
    others = sorted({str(r.get("account")) for r in e6 if str(r.get("account")) != me})
    return R("Unknown", None, "E6", reason="no pairing history in the evidence", paired_with=others[:10])


@signal("s13_first_use")
def s13(ctx, p):
    e13 = ctx.rows("E13")
    if not e13:
        return unknown("combination details (E13) not gathered")
    first = _date(e13[0].get("first_used"))
    start = _date(ctx.binds.get("p_period_start"))
    if first is None or start is None:
        return unknown("first use date not known")
    return R("Yes" if first >= start else "No", None, "E13 row 1", first_used=first.date().isoformat())


@signal("s14_same_pattern_before")
def s14(ctx, p):
    e2 = ctx.rows("E2")
    e6 = ctx.rows("E6")
    if e2 is None:
        return unknown("look-back lines (E2) not gathered")
    src = str((e6[0].get("je_source") if e6 else None) or ctx.row.get("je_source") or "")
    periods = sorted({r.get("period_name") for r in e2 if str(r.get("je_source") or "") == src})
    return R("Yes" if periods else "No", None, "E2", source=src, periods=periods[:12])


@signal("s15_one_part_explains")
def s15(ctx, p):
    e7 = ctx.rows("E7")
    if not e7 or not ctx.amount:
        return unknown("group breakdown (E7) not gathered")
    i, r = max(enumerate(e7), key=lambda ir: abs(net_of(ir[1]) or 0))
    n = net_of(r) or 0
    share = abs(n) / abs(_f(ctx.amount)) * 100
    return R("Yes" if share >= _f(p.get("share_pct"), 80) else "No", n, f"E7 row {i + 1}", share_pct=round(share, 1))


@signal("s16_group_new")
def s16(ctx, p):
    e5 = ctx.rows("E5")
    if not e5:
        return unknown("group trend (E5) not gathered")
    z = _prior_zero(e5, ctx.binds.get("p_period"))
    return unknown("current period missing from E5") if z is None else R("Yes" if z else "No", ctx.amount, "E5")


@signal("s17_known_difference")
def s17(ctx, p):
    known = [_f(x) for x in _csv(p.get("known_amounts"))]
    if not known:
        return R("No", None, None, reason="no known differences set up")
    hit = [k for k in known if abs(abs(k) - abs(_f(ctx.amount))) < 0.01]
    return R("Yes" if hit else "No", hit[0] if hit else None, "settings")


@signal("s18_diff_equals_manual")
def s18(ctx, p):
    e8 = ctx.rows("E8")
    if e8 is None:
        return unknown("GL side split (E8) not gathered")
    idx = [i for i, r in enumerate(e8) if str(r.get("part")) == "Manual or other"]
    man = sum(_f(e8[i].get("amount")) for i in idx)
    if not idx:
        return R("No", 0, "E8")
    return R("Yes" if _close(man, _f(ctx.amount), _f(p.get("match_pct"), 1)) else "Partly", man, _rows_ref("E8", idx))


@signal("s19_diff_equals_untransferred")
def s19(ctx, p):
    for code in ("E11", "E9"):
        rows = ctx.rows(code)
        if rows and any("gl_transfer_status_code" in r for r in rows):
            idx = [i for i, r in enumerate(rows) if str(r.get("gl_transfer_status_code") or "") not in ("Y",)]
            amt = sum(net_of(rows[i]) or 0 for i in idx)
            if not idx:
                return R("No", 0, code)
            return R("Yes" if _close(amt, _f(ctx.amount), _f(p.get("match_pct"), 1)) else "Partly", amt,
                     _rows_ref(code, idx))
    return unknown("no subledger entries with a GL transfer status in the evidence")


@signal("s20_diff_clears")
def s20(ctx, p):
    return unknown("next-period subledger vs GL figures are not part of the evidence for this check")


@signal("s21_same_diff_last_period")
def s21(ctx, p):
    h = ctx.history
    if not h or not h.prior_run_id:
        return unknown("no run for the prior period")
    prev = (h.prior.get(ctx.info["check_code"]) or {}).get(ctx.info["key"])
    if not prev:
        return R("No", None, f"run {h.prior_run_id}")
    same = abs(_f(prev.get("amount")) - _f(ctx.amount)) < 0.01
    return R("Same" if same else "Different", prev.get("amount"), f"run {h.prior_run_id}")


@signal("s22_older_than_limit")
def s22(ctx, p):
    days = ctx.info.get("s_values", {}).get("s_days")
    d = _date(ctx.row.get("item_date"))
    end = _date(ctx.binds.get("p_period_end"))
    if days in (None, "") or d is None or end is None:
        return unknown("no age limit (s_days) or item date")
    age = (end - d).days
    return R("Yes" if age > _f(days) else "No", ctx.amount, "exception row", age_days=age, limit_days=days)


@signal("s23_error_present")
def s23(ctx, p):
    e9 = ctx.rows("E9")
    if e9 is None:
        return unknown("subledger item detail (E9) not gathered")
    idx = [i for i, r in enumerate(e9) if r.get("encoded_msg") or r.get("message_number")
           or str(r.get("process_status_code") or "").upper() in ("E", "I")]
    return R("Yes" if idx else "No", None, _rows_ref("E9", idx) if idx else "E9")


@signal("s24_flagged_last_run")
def s24(ctx, p):
    prev = ctx.info.get("previous")
    if prev:
        return R("Yes", prev.get("amount"), f"run {prev.get('run_id')}", first_seen_run_id=prev.get("first_seen_run_id"))
    h = ctx.history
    return R("No", None, f"run {h.last_run_of_check.get(ctx.info['check_code'])}" if h and
             h.last_run_of_check.get(ctx.info["check_code"]) else None)


@signal("s25_matching_item")
def s25(ctx, p):
    return unknown("no candidate matching items in the evidence for this check")


@signal("s26_failed_after_rerun")
def s26(ctx, p):
    e10 = ctx.rows("E10")
    if not e10 or "status_code" not in e10[0]:
        return unknown("program run history (E10) not gathered")
    bad = [i for i, r in enumerate(e10) if str(r.get("status_code")) in ("E", "G")]
    yes = len(e10) >= 2 and len(bad) >= 2 and 0 in bad
    return R("Yes" if yes else "No", None, _rows_ref("E10", bad) if bad else "E10", runs=len(e10), failed=len(bad))


@signal("s27_blocks_close")
def s27(ctx, p):
    status = str(ctx.row.get("status") or "").upper()
    blocking = ctx.check.get("severity") == "HIGH" or status in ("ERROR", "E", "U", "OPEN", "UNPOSTED", "FAILED")
    return R("Yes" if blocking else "No", None, "exception row", status=status or None, severity=ctx.check.get("severity"))


@signal("s28_known_error")
def s28(ctx, p):
    known = [k.upper() for k in _csv(p.get("known_errors"))]
    e10 = ctx.rows("E10")
    if not known:
        return R("No", None, None, reason="no known errors set up")
    if not e10:
        return unknown("close item detail (E10) not gathered")
    idx = [i for i, r in enumerate(e10) if any(k in str(r.get("completion_text") or "").upper() for k in known)]
    return R("Yes" if idx else "No", None, _rows_ref("E10", idx) if idx else "E10")


@signal("s29_outside_hours")
def s29(ctx, p):
    e6 = ctx.rows("E6")
    if not e6:
        return unknown("whole journal (E6) not gathered")
    d = _date(e6[0].get("creation_date"))
    if d is None or (d.hour, d.minute, d.second) == (0, 0, 0):
        return unknown("creation time not known")
    a, b = int(_f(p.get("start_hour"), 7)), int(_f(p.get("end_hour"), 20))
    return R("Yes" if d.hour < a or d.hour >= b else "No", None, "E6 row 1", created=d.isoformat(sep=" "))


@signal("s30_under_limit")
def s30(ctx, p):
    lim = _f(p.get("limit"), 50000)
    band = _f(p.get("band_pct"), 5)
    a = abs(_f(ctx.amount))
    return R("Yes" if lim * (1 - band / 100) <= a < lim else "No", ctx.amount, "exception row", limit=lim)


@signal("s31_generic_description")
def s31(ctx, p):
    e6 = ctx.rows("E6")
    if not e6:
        return unknown("whole journal (E6) not gathered")
    words = {w.upper() for w in _csv(p.get("generic_words"))}
    mn = int(_f(p.get("min_length"), 10))
    line = next((r for r in e6 if r.get("je_line_num") == ctx.row.get("je_line_num")), e6[0])
    desc = str(line.get("line_description") or line.get("journal_description") or "").strip()
    bad = len(desc) < mn or desc.upper() in words or any(desc.upper().startswith(w) and len(desc) <= len(w) + 3 for w in words)
    return R("Yes" if bad else "No", None, f"E6 row {e6.index(line) + 1}", description=desc[:80])


@signal("s32_within_budget")
def s32(ctx, p):
    e12 = ctx.rows("E12")
    if not e12:
        return unknown("budget history (E12) not gathered")
    cur = next((r for r in e12 if r.get("period_name") == ctx.binds.get("p_period")), None)
    if not cur or cur.get("budget_amount") is None:
        return unknown("no budget for the period")
    a, b = _f(cur.get("actual_amount")), _f(cur.get("budget_amount"))
    ok = abs(a - b) <= abs(b) * _f(p.get("band_pct"), 10) / 100
    return R("Yes" if ok else "No", b, "E12", actual=a)


@signal("s33_new_combination")
def s33(ctx, p):
    e13 = ctx.rows("E13")
    if not e13:
        return unknown("combination details (E13) not gathered")
    created = _date(e13[0].get("creation_date"))
    end = _date(ctx.binds.get("p_period_end"))
    if created is None or end is None:
        return unknown("creation date not known")
    days = int(_f(p.get("periods"), 3)) * 31
    return R("Yes" if (end - created).days <= days else "No", None, "E13 row 1", created=created.date().isoformat())


@signal("s34_usually_posted")
def s34(ctx, p):
    e10 = ctx.rows("E10")
    if e10 is None or (e10 and "period_name" not in e10[0]):
        return unknown("expected-journal history (E10) not gathered")
    n = len({r.get("period_name") for r in e10})
    return R("Yes" if n >= int(_f(p.get("periods"), 3)) else "No", None, "E10", periods_posted=n)


# ============================================================================
# generic_rule: a signal whose logic is stored in RAC_GL_AUDIT_SIGNALS.RULE_JSON instead of Python.
# The rule can only use the fixed building blocks below (no free code is ever run from the table).
#
# RULE_JSON = {
#   "type":  any_match | top_share | sum_vs_amount | field_check | compare_fields,
#   "from":  [ {"evidence": "E6", "shape": "line", ...}, {"evidence": "E1"} ]   first usable entry is used
#            evidence: an evidence code (E1..E14) or EXCEPTION (the exception row itself)
#            optional per entry: shape, need_col, row ("first"), amount, ref, where, any, detail, count_detail
#   "where": [cond, ...]  all must be true          "any": [cond, ...]  at least one must be true
#   cond   = {"col": <column>, "op": <op>, "value": <value>}   text compares ignore case unless "exact": true
#   column : row column name | "net" | {"max": [c1, c2]} | {"abs": c} | "row.<col>" | "check.<field>"
#   op     : eq ne in not_in gt ge lt le empty not_empty starts_with contains contains_any round_to date_ge date_lt
#   value  : literal | "$name" (DEFAULT_PARAMS_JSON setting or bind, e.g. $manual_sources, $p_period_end)
#            | {"calc": "$limit * (1 - $band_pct / 100)"} | {"date": "$p_period_end", "add_days": <value>}
#   "amount": matched (default) | exception | none        "ref": fixed REF_TEXT
#   "detail": {"name": <value or row.x / check.x / first.x / top.x>}   extra fields saved in DETAIL_JSON
#   "yes" / "no" / "partly": result words (default Yes / No / Partly)
#   top_share: "share_param" (default share_pct)   sum_vs_amount: "value_col" (default net), "match_param"
#   compare_fields: "col_a", "col_b", "empty_b_unknown"     "unknown_text": reason when no evidence is usable
#   "defaults": {"share_pct": 80}  used when DEFAULT_PARAMS_JSON does not set the value
# }
# ============================================================================

import ast as _ast
import operator as _op
import re as _re

RULE_TYPES = {"any_match", "top_share", "sum_vs_amount", "field_check", "compare_fields"}
RULE_OPS = {"eq", "ne", "in", "not_in", "gt", "ge", "lt", "le", "empty", "not_empty", "starts_with", "contains",
            "contains_any", "round_to", "date_ge", "date_lt"}
_NO_VALUE_OPS = {"empty", "not_empty"}


class RuleUnknown(Exception):
    """A value the rule needs is not known (e.g. period end date) -> the signal is Unknown."""


_CALC_OPS = {_ast.Add: _op.add, _ast.Sub: _op.sub, _ast.Mult: _op.mul, _ast.Div: _op.truediv,
             _ast.USub: _op.neg, _ast.UAdd: _op.pos}


def _calc(expr: str) -> float:
    """Safe arithmetic: numbers, + - * / and brackets only."""
    def ev(n):
        if isinstance(n, _ast.Expression):
            return ev(n.body)
        if isinstance(n, _ast.Constant) and isinstance(n.value, (int, float)):
            return float(n.value)
        if isinstance(n, _ast.BinOp) and type(n.op) in _CALC_OPS:
            return _CALC_OPS[type(n.op)](ev(n.left), ev(n.right))
        if isinstance(n, _ast.UnaryOp) and type(n.op) in _CALC_OPS:
            return _CALC_OPS[type(n.op)](ev(n.operand))
        raise ValueError(f"not allowed in calc: {expr}")
    return ev(_ast.parse(expr, mode="eval"))


class _RuleEnv:
    def __init__(self, ctx: Ctx, p: Dict[str, Any]):
        self.ctx, self.p = ctx, p
        self.first: Optional[Dict[str, Any]] = None
        self.top: Optional[Dict[str, Any]] = None

    def name(self, n: str) -> Any:
        v = self.p.get(n) if n in self.p else self.ctx.binds.get(n)
        if v is None or v == "":
            raise RuleUnknown(f"{n} not known")
        return v

    def value(self, v: Any) -> Any:
        if isinstance(v, str) and v.startswith("$"):
            return self.name(v[1:])
        if isinstance(v, dict) and "calc" in v:
            return _calc(_re.sub(r"\$(\w+)", lambda m: repr(_f(self.name(m.group(1)))), str(v["calc"])))
        if isinstance(v, dict) and "date" in v:
            d = _date(self.value(v["date"]))
            if d is None:
                raise RuleUnknown(f"{v['date']} is not a date")
            return d + _dt.timedelta(days=_f(self.value(v.get("add_days", 0))))
        return v

    def ref(self, v: Any) -> Any:
        """Detail values: row.x / check.x / first.x / top.x, or a value."""
        if isinstance(v, str):
            for pre, src in (("row.", self.ctx.row), ("check.", self.ctx.check), ("first.", self.first),
                             ("top.", self.top)):
                if v.startswith(pre):
                    return (src or {}).get(v[len(pre):])
        out = self.value(v)
        return out.date().isoformat() if isinstance(out, _dt.datetime) else out

    def col(self, row: Dict[str, Any], c: Any) -> Any:
        if isinstance(c, dict) and "max" in c:
            return max(_f(row.get(x)) for x in c["max"])
        if isinstance(c, dict) and "abs" in c:
            return abs(_f(self.col(row, c["abs"])))
        if c == "net":
            return net_of(row)
        if isinstance(c, str) and c.startswith("row."):
            return self.ctx.row.get(c[4:])
        if isinstance(c, str) and c.startswith("check."):
            return self.ctx.check.get(c[6:])
        return row.get(c)


def _as_list(v: Any) -> List[str]:
    return [str(x).strip().upper() for x in v] if isinstance(v, (list, tuple)) else [x.upper() for x in _csv(v)]


def _cond(env: _RuleEnv, row: Dict[str, Any], c: Dict[str, Any]) -> bool:
    op = c["op"]
    a = env.col(row, c["col"])
    if op == "empty":
        return a is None or str(a).strip() == ""
    if op == "not_empty":
        return bool(a) and str(a).strip() != ""
    b = env.value(c.get("value"))
    exact = bool(c.get("exact"))                 # "exact": true -> case and spaces must match
    up = (lambda x: x) if exact else (lambda x: x.strip().upper())
    sa = up(str(a if a is not None else ""))
    if op in ("eq", "ne"):
        same = sa == up(str(b if b is not None else ""))
        return same if op == "eq" else not same
    if op in ("in", "not_in"):
        items = ([str(x) for x in b] if isinstance(b, (list, tuple)) else _csv(b)) if exact else _as_list(b)
        hit = sa in items
        return hit if op == "in" else not hit
    if op == "starts_with":
        return sa.startswith(str(b).upper())
    if op == "contains":
        return str(b).upper() in sa
    if op == "contains_any":
        return any(k in sa for k in _as_list(b))
    if op in ("gt", "ge", "lt", "le"):
        try:
            x, y = float(a), float(b)
        except (TypeError, ValueError):
            return False
        return {"gt": x > y, "ge": x >= y, "lt": x < y, "le": x <= y}[op]
    if op == "round_to":
        step = _f(b) or 1
        x = abs(_f(a))
        return abs(x / step - round(x / step)) < 1e-9
    if op in ("date_ge", "date_lt"):
        x, y = _date(a), _date(b)
        if x is None or y is None:
            return False
        return x >= y if op == "date_ge" else x < y
    raise ValueError(f"unknown op {op}")


def _matches(env: _RuleEnv, row: Dict[str, Any], where: List[Dict], anyof: List[Dict]) -> bool:
    return all(_cond(env, row, c) for c in where) and (not anyof or any(_cond(env, row, c) for c in anyof))


def _pick_source(ctx: Ctx, rule: Dict[str, Any]):
    tried = []
    for e in rule.get("from") or [{"evidence": "EXCEPTION"}]:
        if e.get("shape") and e["shape"] != ctx.shape:
            continue
        code = e["evidence"]
        tried.append(code)
        if code == "EXCEPTION":
            amt = _f(ctx.amount)
            return e, code, [{**(ctx.row or {}), "amount": ctx.amount, "abs_amount": abs(amt)}]
        rows = ctx.rows(code)
        if rows is None:
            continue
        if e.get("need_col") and not (rows and any(e["need_col"] in r for r in rows)):
            continue
        return e, code, rows
    raise RuleUnknown(rule.get("unknown_text") or f"{' or '.join(tried) or 'evidence'} not gathered")


@signal("generic_rule")
def generic_rule(ctx: Ctx, p):
    rule = p.get("_rule")
    if not rule:
        return unknown("RULE_JSON is empty for this signal")
    p = {**(rule.get("defaults") or {}), **p}      # rule defaults, then DEFAULT_PARAMS_JSON / check overrides
    env = _RuleEnv(ctx, p)
    try:
        entry, code, rows = _pick_source(ctx, rule)
        opt = {**rule, **entry}                       # per-source options override the rule's
        if opt.get("row") == "first":
            rows = rows[:1]
        env.first = rows[0] if rows else None
        yes, no, partly = opt.get("yes", "Yes"), opt.get("no", "No"), opt.get("partly", "Partly")
        detail = {k: env.ref(v) for k, v in (opt.get("detail") or {}).items()}
        kind = rule["type"]

        if kind in ("any_match", "field_check"):
            idx = [i for i, r in enumerate(rows) if _matches(env, r, opt.get("where") or [], opt.get("any") or [])]
            how = opt.get("amount", "exception" if kind == "field_check" else "matched")
            amount = (ctx.amount if how == "exception" else None if how == "none"
                      else (sum(net_of(rows[i]) or 0 for i in idx) if idx else 0))
            ref = opt.get("ref") or (_rows_ref(code, idx) if idx else code)
            if kind == "any_match" and opt.get("count_detail", how == "matched"):
                detail = {"lines": len(idx), **detail}
            return R(yes if idx else no, amount, ref, **detail)

        if kind == "top_share":
            if not rows or not ctx.amount:
                raise RuleUnknown(rule.get("unknown_text") or f"{code} not gathered")
            i, r = max(enumerate(rows), key=lambda ir: abs(net_of(ir[1]) or 0))
            env.top = r
            detail = {k: env.ref(v) for k, v in (opt.get("detail") or {}).items()}
            n = net_of(r) or 0
            share = abs(n) / abs(_f(ctx.amount)) * 100
            limit = _f(env.value("$" + opt.get("share_param", "share_pct")), 80)
            return R(yes if share >= limit else no, n, f"{code} row {i + 1}", share_pct=round(share, 1), **detail)

        if kind == "sum_vs_amount":
            idx = [i for i, r in enumerate(rows) if _matches(env, r, opt.get("where") or [], opt.get("any") or [])]
            vc = opt.get("value_col", "net")
            total = sum((net_of(rows[i]) or 0) if vc == "net" else _f(rows[i].get(vc)) for i in idx)
            if not idx:
                return R(no, 0, opt.get("ref") or code, **detail)
            pct = _f(env.value("$" + opt.get("match_param", "match_pct")), 1)
            return R(yes if _close(total, _f(ctx.amount), pct) else partly, total, _rows_ref(code, idx), **detail)

        if kind == "compare_fields":
            if not rows:
                raise RuleUnknown(rule.get("unknown_text") or f"{code} not gathered")
            a, b = rows[0].get(opt["col_a"]), rows[0].get(opt["col_b"])
            if not b and opt.get("empty_b_unknown"):
                raise RuleUnknown(opt["empty_b_unknown"])
            same = str(a).strip().upper() == str(b).strip().upper()
            return R(yes if same else no, None, opt.get("ref") or f"{code} row 1", **detail)

        return unknown(f"unknown rule type {kind}")
    except RuleUnknown as e:
        return unknown(str(e))


def validate_rule(rule: Any) -> List[str]:
    """Checked when the setup is loaded, so a wrong rule stops the run with a clear message."""
    if not isinstance(rule, dict):
        return ["RULE_JSON must be a JSON object"]
    errs = []
    if rule.get("type") not in RULE_TYPES:
        errs.append(f"type must be one of {sorted(RULE_TYPES)}")
    entries = rule.get("from") or []
    if not isinstance(entries, list):
        errs.append("from must be a list")
        entries = []
    for e in entries:
        if not isinstance(e, dict) or not e.get("evidence"):
            errs.append("every from entry needs an evidence code")
    conds = list(rule.get("where") or []) + list(rule.get("any") or [])
    for e in entries:
        if isinstance(e, dict):
            conds += list(e.get("where") or []) + list(e.get("any") or [])
    for c in conds:
        if not isinstance(c, dict) or "col" not in c or c.get("op") not in RULE_OPS:
            errs.append(f"bad condition {c}: needs col and op in {sorted(RULE_OPS)}")
        elif c["op"] not in _NO_VALUE_OPS and "value" not in c:
            errs.append(f"condition on {c['col']} needs a value")
    if rule.get("type") == "compare_fields" and not (rule.get("col_a") and rule.get("col_b")):
        errs.append("compare_fields needs col_a and col_b")
    for v in _walk_calcs(rule):
        try:
            _calc(_re.sub(r"\$(\w+)", "1", v))
        except Exception:  # noqa: BLE001
            errs.append(f"calc not allowed: {v}")
    return errs


def _walk_calcs(o: Any):
    if isinstance(o, dict):
        if "calc" in o:
            yield str(o["calc"])
        for v in o.values():
            yield from _walk_calcs(v)
    elif isinstance(o, list):
        for v in o:
            yield from _walk_calcs(v)


# ============================================================================

def compute(ctx: Ctx, codes: List[str], cfg_signals: Dict[str, Dict[str, Any]], overrides: Dict[str, Any],
            needs: Optional[Dict[str, List[str]]] = None):
    """needs = RAC_GL_AUDIT_SIGNAL_EVIDENCE (signal code -> evidence codes it can use; some are alternatives,
    e.g. S2 reads E1 or E6). A signal is skipped with result Unknown when none of its evidence was gathered for
    this exception. RUN_HISTORY (earlier runs) is always there."""
    out = []
    for code in codes:
        s = cfg_signals.get(code)
        if not s:
            continue
        params = {**(s.get("params") or {}), **((overrides or {}).get(code) or {})}
        if s.get("rule"):
            params["_rule"] = s["rule"]                 # RULE_JSON, used by generic_rule
        listed = [e for e in (needs or {}).get(code, []) if e != "RUN_HISTORY"]
        if listed and not any(e in ctx.ev for e in listed):
            res = unknown(f"evidence {' or '.join(listed)} was not gathered for this exception")
            res["code"] = code
            res["name"] = s["name"]
            out.append(res)
            continue
        try:
            res = REGISTRY[s["python_function"]](ctx, params)
        except Exception as e:  # noqa: BLE001  (one bad signal never stops the exception)
            res = unknown(f"signal error: {e}")
        res["code"] = code
        res["name"] = s["name"]
        out.append(res)
    return out
