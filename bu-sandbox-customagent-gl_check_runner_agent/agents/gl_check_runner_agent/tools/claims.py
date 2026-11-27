"""
Step 8b — Python checks every claim in the AI answer against the evidence package in memory.
No query is run here. Amounts must match to CLAIM_AMOUNT_TOLERANCE (0.01).

Claim kinds (the AI must use one of these):
  AMOUNT  {"source":"E1","row":3,"column":"accounted_dr","value":48200}     one row's number
          column "net" = accounted_dr - accounted_cr (or amount)
  FIELD   {"source":"E1","row":3,"column":"je_source","value":"Manual"}       one row's text / date
  TOTAL   {"source":"E1","column":"net","value":1950,"filter":{"je_source":"Manual"}}  sum over rows
  COUNT   {"source":"E1","value":3,"filter":{"je_source":"Manual"}}           number of rows
  SIGNAL  {"source":"S1","value":"Partly"} or {"source":"S1","column":"amount","value":48200}
          or a detail field shown with the signal: {"source":"S9","column":"share_pct","value":96.1}
Source "EXCEPTION" is the check row itself (row is ignored). Extra queries are X1, X2, X3.
The causes must be ACTIVE causes and the fixes must be in the check's ALLOWED_FIXES.
"""

from __future__ import annotations

from typing import Any, Dict, List, Tuple

from gl_check_runner_agent.tools.evidence import net_of


def _num(v: Any):
    try:
        if isinstance(v, str):
            v = v.replace(",", "").strip()
        return float(v)
    except (TypeError, ValueError):
        return None


def _val(row: Dict[str, Any], col: str):
    c = (col or "").lower()
    if c in ("net", "net_amount"):
        return net_of(row)
    return row.get(c)


def _match(row: Dict[str, Any], flt: Dict[str, Any]) -> bool:
    for k, v in (flt or {}).items():
        rv = _val(row, k)
        if _num(v) is not None and _num(rv) is not None:
            if abs(_num(v) - _num(rv)) > 0.005:
                return False
        elif str(rv or "").strip().upper() != str(v or "").strip().upper():
            return False
    return True


def _same_text(a: Any, b: Any) -> bool:
    sa, sb = str(a if a is not None else "").strip().upper(), str(b if b is not None else "").strip().upper()
    if sa == sb:
        return True
    if len(sa) >= 10 and len(sb) >= 10 and sa[:10] == sb[:10] and sa[4:5] == "-":   # dates: day is enough
        return True
    na, nb = _num(a), _num(b)
    return na is not None and nb is not None and abs(na - nb) < 0.005


def _detail_match(col: str, actual: Any, value: Any, tol: float) -> bool:
    a, v = _num(actual), _num(value)
    if a is None or v is None:
        return _same_text(actual, value)
    if col.endswith("pct"):                 # 96.1 (percent) or 0.961 (fraction) are both accepted, to 0.1 point
        return abs(a - v) <= 0.1 or abs(a - v * 100) <= 0.1
    return abs(a - v) <= tol or abs(abs(a) - abs(v)) <= tol


def verify(answer: Dict[str, Any], package: Dict[str, Dict[str, Any]], exception_row: Dict[str, Any],
           signals: List[Dict[str, Any]], active_causes: Dict[str, Any], allowed_fixes: List[str],
           tol: float = 0.01) -> Tuple[List[Dict[str, Any]], List[Dict[str, Any]]]:
    """-> (checked claims with result, failed claims with reason)."""
    checked, failed = [], []
    sigs = {s["code"].upper(): s for s in signals}

    def fail(c, why):
        c = {**c, "passed": False, "why": why}
        checked.append(c)
        failed.append(c)

    for c in answer.get("causes") or []:
        code = str(c.get("cause_code") or "").upper()
        if code not in active_causes:
            fail({"kind": "CAUSE", "source": code, "text": c.get("why")}, f"{code} is not an ACTIVE cause")
    for f in answer.get("fixes") or []:
        code = str(f.get("fix_code") or "").upper()
        if code not in allowed_fixes:
            fail({"kind": "FIX", "source": code, "text": f.get("why")},
                 f"{code} is not in this check's ALLOWED_FIXES ({', '.join(allowed_fixes)})")

    for c in answer.get("claims") or []:
        kind = str(c.get("kind") or "").upper()
        src = str(c.get("source") or "").upper()
        value = c.get("value")
        try:
            if kind == "SIGNAL":
                s = sigs.get(src)
                col = (c.get("column") or "value").lower()
                if not s:
                    fail(c, f"no signal {src} for this exception")
                elif col in ("amount", "result_amount"):
                    ok = _num(s.get("amount")) is not None and _num(value) is not None and \
                        abs(abs(_num(s["amount"])) - abs(_num(value))) <= tol
                    (checked.append({**c, "passed": True}) if ok else
                     fail(c, f"{src} amount is {s.get('amount')}, not {value}"))
                elif col in ("value", "result_value"):
                    (checked.append({**c, "passed": True}) if _same_text(s.get("value"), value) else
                     fail(c, f"{src} is '{s.get('value')}', not '{value}'"))
                else:                                   # a detail field shown with the signal, e.g. S9 share_pct
                    detail = s.get("detail") or {}
                    if col not in detail:
                        fail(c, f"{src} has no field '{col}' (fields: {', '.join(detail) or 'none'})")
                    elif _detail_match(col, detail[col], value, tol):
                        checked.append({**c, "passed": True, "actual": detail[col]})
                    else:
                        fail(c, f"{src} {col} is {detail[col]}, not {value}")
                continue
            if src == "EXCEPTION":
                rows = [exception_row]
            else:
                ent = package.get(src)
                if not ent:
                    fail(c, f"no evidence {src} for this exception")
                    continue
                if ent.get("status") != "OK":
                    fail(c, f"evidence {src} was not available ({ent.get('reason')})")
                    continue
                rows = ent["rows"]
            if kind in ("AMOUNT", "FIELD"):
                if src == "EXCEPTION":
                    row = rows[0]
                else:
                    n = int(c.get("row") or 0)
                    if n < 1 or n > len(rows):
                        fail(c, f"{src} has {len(rows)} rows; row {c.get('row')} does not exist")
                        continue
                    row = rows[n - 1]
                actual = _val(row, c.get("column"))
                if kind == "AMOUNT":
                    if _num(actual) is None or _num(value) is None:
                        fail(c, f"{src}.{c.get('column')} is '{actual}', not a number to compare")
                    elif abs(abs(_num(actual)) - abs(_num(value))) <= tol:     # a credit may be stated as positive
                        checked.append({**c, "passed": True, "actual": actual})
                    else:
                        fail(c, f"{src} row {c.get('row') or 1} {c.get('column')} is {actual}, not {value}")
                else:
                    if _same_text(actual, value):
                        checked.append({**c, "passed": True, "actual": actual})
                    else:
                        fail(c, f"{src} row {c.get('row') or 1} {c.get('column')} is '{actual}', not '{value}'")
            elif kind in ("TOTAL", "COUNT"):
                sel = [r for r in rows if _match(r, c.get("filter") or {})]
                if kind == "COUNT":
                    actual = len(sel)
                    ok = _num(value) is not None and int(_num(value)) == actual
                else:
                    vals = [_num(_val(r, c.get("column") or "net")) for r in sel]
                    actual = round(sum(v for v in vals if v is not None), 2)
                    ok = _num(value) is not None and (abs(actual - _num(value)) <= tol or
                                                      abs(abs(actual) - abs(_num(value))) <= tol)
                if ok:
                    checked.append({**c, "passed": True, "actual": actual})
                else:
                    fail(c, f"{kind.lower()} of {src}{' where ' + str(c.get('filter')) if c.get('filter') else ''}"
                            f" is {actual}, not {value}")
            else:
                fail(c, f"unknown claim kind '{kind}' (use AMOUNT, FIELD, TOTAL, COUNT or SIGNAL)")
        except Exception as e:  # noqa: BLE001
            fail(c, f"could not check: {e}")
    return checked, failed
