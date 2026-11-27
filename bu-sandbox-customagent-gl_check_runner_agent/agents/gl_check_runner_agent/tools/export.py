"""
Excel download of exceptions (Run now -> "Download Excel", run page, Exceptions page).

Sheet "Exceptions": Check, Account number, Exception amount, AI comments (the AI explanation and the
suggested fix); Period and Run are added when the file covers more than one run. Sheet "About" says which
run(s) and filters the file covers. Built with openpyxl in memory; nothing is written to disk.
"""

from __future__ import annotations

import datetime as _dt
import io
from typing import Any, Dict, Iterable, List, Optional, Tuple

HEADERS: List[Tuple[str, int]] = [
    ("Check", 40), ("Account number", 34), ("Exception amount", 18), ("AI comments", 95),
]
MULTI_RUN = [("Period", 10), ("Run", 8)]         # added when the file covers more than one run


def account_text(e: Dict[str, Any]) -> str:
    if e.get("account_number"):
        return str(e["account_number"])
    if e.get("account"):
        return f"{e['company']}-{e['account']}" if e.get("company") else str(e["account"])
    return str(e.get("group_value") or e.get("item_ref") or e.get("exception_key") or "")


def journal_text(e: Dict[str, Any]) -> str:
    if not e.get("je_header_id"):
        return ""
    name = e.get("je_name") or f"JE {e['je_header_id']}"
    return f"{name} (line {e['je_line_num']})" if e.get("je_line_num") else str(name)


def fix_text(e: Dict[str, Any], fix_names: Dict[str, str]) -> str:
    out = []
    for f in e.get("fixes") or []:
        code = f.get("fix_code") or ""
        name = fix_names.get(code, "")
        why = f.get("why") or ""
        out.append(" — ".join(x for x in (f"{code} {name}".strip(), why) if x))
    return "\n".join(out)


def cause_text(e: Dict[str, Any], cause_names: Dict[str, str]) -> str:
    out = []
    for c in e.get("causes") or []:
        code = c.get("cause_code") or ""
        head = f"{code} {cause_names.get(code, '')}".strip()
        if c.get("confidence"):
            head += f" ({c['confidence']})"
        out.append(" — ".join(x for x in (head, c.get("why") or "") if x))
    return "\n".join(out)


def hint_text(e: Dict[str, Any]) -> str:
    return "\n".join(f["journal_hint"] for f in (e.get("fixes") or []) if f.get("journal_hint"))


def ai_comments(e: Dict[str, Any], fix_names: Dict[str, str]) -> str:
    """The AI answer as plain text: explanation, then the suggested fix (and journal hint)."""
    if e.get("run_state") == "CLEARED":
        return "Cleared: no longer found by this check."
    parts = [str(e.get("explanation") or "").strip() or "No AI answer saved yet."]
    for f in e.get("fixes") or []:
        name = fix_names.get(f.get("fix_code") or "", "") or f.get("fix_code") or ""
        why = (f.get("why") or "").strip()
        parts.append("Suggested fix: " + name + (f" — {why[0].upper() + why[1:]}" if why else ""))
        if f.get("journal_hint"):
            parts.append("Journal: " + str(f["journal_hint"]))
    return "\n".join(p for p in parts if p)


def exception_text(e: Dict[str, Any]) -> str:
    if e.get("run_state") == "CLEARED":
        return "Cleared: no longer found by this check"
    return e.get("explanation") or (e.get("check_name") or "")


def build(rows: Iterable[Dict[str, Any]], about: List[Tuple[str, Any]], fix_names: Dict[str, str],
          cause_names: Dict[str, str], ledger_names: Optional[Dict[Any, str]] = None) -> bytes:
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Font, PatternFill
    from openpyxl.utils import get_column_letter

    ledger_names = ledger_names or {}
    wb = Workbook()
    ws = wb.active
    ws.title = "Exceptions"
    head_fill = PatternFill("solid", fgColor="17171A")
    head_font = Font(bold=True, color="FFFFFF")
    wrap = Alignment(wrap_text=True, vertical="top")
    top = Alignment(vertical="top")

    rows = list(rows)
    multi = len({e.get("run_id") for e in rows}) > 1
    heads = HEADERS + (MULTI_RUN if multi else [])
    ws.append([h for h, _ in heads])
    for i, (_, w) in enumerate(heads, 1):
        c = ws.cell(row=1, column=i)
        c.fill, c.font, c.alignment = head_fill, head_font, Alignment(vertical="center")
        ws.column_dimensions[get_column_letter(i)].width = w
    ws.row_dimensions[1].height = 22

    n = 0
    for e in rows:
        n += 1
        vals = [f"{e.get('check_code')} {e.get('check_name') or ''}".strip(), account_text(e),
                _num(e.get("amount")), ai_comments(e, fix_names)]
        if multi:
            vals += [e.get("period_name"), e.get("run_id")]
        ws.append(vals)
        r = ws.max_row
        for i in range(1, len(heads) + 1):
            ws.cell(row=r, column=i).alignment = wrap if i in (1, 4) else top
        ws.cell(row=r, column=3).number_format = "#,##0.00;[Red]-#,##0.00"

    ws.freeze_panes = "B2"
    if n:
        ws.auto_filter.ref = f"A1:{get_column_letter(len(heads))}{n + 1}"

    info = wb.create_sheet("About")
    info.column_dimensions["A"].width = 24
    info.column_dimensions["B"].width = 90
    info.append(["GL Audit Check Runner — exceptions"])
    info["A1"].font = Font(bold=True, size=13)
    for k, v in [("Exported", _dt.datetime.now().strftime("%Y-%m-%d %H:%M")), ("Exceptions in file", n)] + list(about):
        info.append([k, "" if v is None else str(v)])
    info.append([])
    info.append(["Note", "Journals that reverse another journal (REVERSED_JE_HEADER_ID) or were generated from one "
                         "(PARENT_JE_HEADER_ID) are left out."])

    buf = io.BytesIO()
    wb.save(buf)
    return buf.getvalue()


def _num(v: Any) -> Any:
    try:
        return None if v is None or v == "" else float(v)
    except (TypeError, ValueError):
        return v
