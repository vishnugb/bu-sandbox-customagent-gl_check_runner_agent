"""
Demo EBS data (SQLite) — sample values only, built so the 12 ACTIVE checks of the setup package
find something in ledger 2021 "US Primary", period OCT-26:

  CHK-06  2150 / company 110 = -50,150.00 (should be zero): 38 October lines, a 48,200.00 accrual on
          31-Oct flagged to reverse in NOV-26, 3 late manual lines of 1,950.00 by JSMITH
  CHK-01  AR 1210 / company 120 credit -12,500.00 (a customer receipt posted twice)
  CHK-04  AP 2010 / company 130 debit 8,400.00 (a payment posted twice)
  CHK-05  company 140 trial balance out by 250.00 (unbalanced spreadsheet journal)
  CHK-07  manual journals on control accounts 1410, 1510 and 1590 (company 110)
  CHK-09  COGS-recognition line on 6100; CHK-10 sales-invoice journal posted to 6100
  CHK-11  4100 lines with a location / a product value; CHK-12 a 5100 line with a product value
  CHK-14  12,500,000.00 capital injection lines
  CHK-02  FA cost 1,300,000 vs GL 1510 1,350,000 (manual GL adjustment of 50,000)
  CHK-03  depreciation 20,000 in FA vs 21,000 in GL 7510 (manual 1,000)
Dates are stored as Julian day numbers (see tools/db.py).
"""

from __future__ import annotations

import datetime as _dt
import os
import sqlite3
from collections import defaultdict

from gl_check_runner_agent.tools.db import to_julian

LEDGER, CUR = 2021, "USD"
MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
TYPES = {"1005": "A", "1210": "A", "1410": "A", "1510": "A", "1590": "A", "1990": "A", "2010": "L", "2150": "L",
         "2160": "L", "2410": "L", "2990": "L", "3000": "O", "4100": "E", "4190": "E", "5100": "R", "6100": "E",
         "7510": "E"}
USERS = {1001: "JSMITH", 1002: "KLEE", 1003: "AR_INTERFACE", 1004: "AP_INTERFACE", 1005: "GL_INTERFACE",
         1006: "FA_INTERFACE", 1007: "LPARK", 1008: "INV_INTERFACE"}
UID = {v: k for k, v in USERS.items()}
SLA = {"Receivables", "Payables", "Assets", "Cost Management", "Inventory"}

DDL = """
CREATE TABLE dual (dummy TEXT);
CREATE TABLE gl_ledgers (ledger_id INTEGER PRIMARY KEY, name TEXT, currency_code TEXT, period_set_name TEXT,
  chart_of_accounts_id INTEGER);
CREATE TABLE gl_period_statuses (application_id INTEGER, ledger_id INTEGER, period_name TEXT, start_date REAL,
  end_date REAL, effective_period_num INTEGER, period_year INTEGER, period_num INTEGER, closing_status TEXT,
  adjustment_period_flag TEXT);
CREATE TABLE gl_code_combinations (code_combination_id INTEGER PRIMARY KEY, segment1 TEXT, segment2 TEXT,
  segment3 TEXT, segment4 TEXT, segment5 TEXT, segment6 TEXT, segment7 TEXT, segment8 TEXT, segment9 TEXT,
  segment10 TEXT, account_type TEXT, enabled_flag TEXT, start_date_active REAL, end_date_active REAL,
  creation_date REAL, created_by INTEGER);
CREATE TABLE gl_balances (ledger_id INTEGER, code_combination_id INTEGER, currency_code TEXT, period_name TEXT,
  actual_flag TEXT, budget_version_id INTEGER, begin_balance_dr REAL, begin_balance_cr REAL, period_net_dr REAL,
  period_net_cr REAL);
CREATE INDEX gl_bal_n1 ON gl_balances (ledger_id, period_name, code_combination_id);
CREATE TABLE gl_je_batches (je_batch_id INTEGER PRIMARY KEY, name TEXT, status TEXT, approval_status_code TEXT,
  approver_employee_id INTEGER, running_total_accounted_dr REAL, default_period_name TEXT);
CREATE TABLE gl_je_headers (je_header_id INTEGER PRIMARY KEY, je_batch_id INTEGER, ledger_id INTEGER, name TEXT,
  je_source TEXT, je_category TEXT, period_name TEXT, status TEXT, actual_flag TEXT, created_by INTEGER,
  creation_date REAL, posted_date REAL, accrual_rev_flag TEXT, accrual_rev_period_name TEXT,
  reversed_je_header_id INTEGER, description TEXT, attribute1 TEXT, running_total_accounted_dr REAL,
  je_from_sla_flag TEXT, currency_code TEXT, default_effective_date REAL, parent_je_header_id INTEGER);
CREATE TABLE gl_je_lines (je_header_id INTEGER, je_line_num INTEGER, ledger_id INTEGER, code_combination_id INTEGER,
  period_name TEXT, effective_date REAL, accounted_dr REAL, accounted_cr REAL, description TEXT, status TEXT);
CREATE INDEX gl_jel_n1 ON gl_je_lines (ledger_id, code_combination_id, period_name);
CREATE INDEX gl_jel_n2 ON gl_je_lines (je_header_id);
CREATE TABLE gl_budget_versions (budget_version_id INTEGER, budget_name TEXT, status TEXT);
CREATE TABLE gl_translation_statuses (ledger_id INTEGER, period_name TEXT, status TEXT);
CREATE TABLE fnd_user (user_id INTEGER PRIMARY KEY, user_name TEXT);
CREATE TABLE fnd_concurrent_programs (concurrent_program_id INTEGER, application_id INTEGER,
  concurrent_program_name TEXT);
CREATE TABLE fnd_concurrent_requests (request_id INTEGER, concurrent_program_id INTEGER,
  program_application_id INTEGER, phase_code TEXT, status_code TEXT, actual_start_date REAL,
  actual_completion_date REAL, completion_text TEXT, argument_text TEXT, requested_by INTEGER);
CREATE TABLE fa_additions_b (asset_id INTEGER PRIMARY KEY, asset_number TEXT, asset_category_id INTEGER, description TEXT);
CREATE TABLE fa_category_books (category_id INTEGER, book_type_code TEXT, asset_cost_acct TEXT,
  deprn_reserve_acct TEXT, deprn_expense_acct TEXT);
CREATE TABLE fa_books (asset_id INTEGER, book_type_code TEXT, cost REAL, date_effective REAL, date_ineffective REAL,
  transaction_header_id_in INTEGER);
CREATE TABLE fa_deprn_periods (book_type_code TEXT, period_name TEXT, period_counter INTEGER, period_open_date REAL,
  period_close_date REAL);
CREATE TABLE fa_distribution_history (distribution_id INTEGER, asset_id INTEGER, code_combination_id INTEGER);
CREATE TABLE fa_deprn_detail (book_type_code TEXT, asset_id INTEGER, period_counter INTEGER, distribution_id INTEGER,
  deprn_amount REAL);
CREATE TABLE fa_deprn_summary (book_type_code TEXT, asset_id INTEGER, period_counter INTEGER, deprn_reserve REAL);
CREATE TABLE fa_transaction_headers (transaction_header_id INTEGER, asset_id INTEGER, book_type_code TEXT,
  transaction_type_code TEXT, transaction_date_entered REAL, date_effective REAL);
CREATE TABLE xla_ae_headers (ae_header_id INTEGER, application_id INTEGER, ledger_id INTEGER, period_name TEXT,
  event_id INTEGER, accounting_date REAL, accounting_entry_status_code TEXT, accounting_entry_type_code TEXT,
  gl_transfer_status_code TEXT, je_category_name TEXT, event_type_code TEXT, description TEXT);
CREATE TABLE xla_ae_lines (ae_header_id INTEGER, application_id INTEGER, ae_line_num INTEGER,
  code_combination_id INTEGER, accounting_class_code TEXT, accounted_dr REAL, accounted_cr REAL);
CREATE TABLE xla_events (event_id INTEGER, application_id INTEGER, entity_id INTEGER, event_type_code TEXT,
  event_date REAL, event_status_code TEXT, process_status_code TEXT);
CREATE TABLE xla_transaction_entities (entity_id INTEGER, application_id INTEGER, entity_code TEXT,
  transaction_number TEXT);
CREATE TABLE xla_accounting_errors (event_id INTEGER, application_id INTEGER, message_number INTEGER, encoded_msg TEXT);
"""


def _periods():
    out = []
    for y in (2025, 2026):
        for m in range(1, 13):
            if y == 2025 and m < 11:
                continue
            start = _dt.date(y, m, 1)
            end = (_dt.date(y + (m == 12), m % 12 + 1, 1) - _dt.timedelta(days=1))
            name = f"{MONTHS[m - 1]}-{str(y)[2:]}"
            status = "C" if (y, m) < (2026, 10) else ("O" if (y, m) <= (2026, 11) else "F")
            out.append((name, start, end, y * 10000 + m, y, m, status))
    return out


class Builder:
    def __init__(self):
        self.ccids = {}
        self.cc_rows = []
        self.headers, self.lines, self.batches = [], [], []
        self.next_h = 5000
        self.periods = {p[0]: p for p in _periods()}

    def ccid(self, co, acct, loc="00000", prod="000"):
        k = (co, acct, loc, prod)
        if k not in self.ccids:
            i = 12000 + len(self.ccids) + 1
            self.ccids[k] = i
            created = _dt.datetime(2026, 10, 12, 9, 14) if (loc, prod) != ("00000", "000") else _dt.datetime(2019, 4, 1)
            self.cc_rows.append((i, co, "00", loc, "000", acct, "00", prod, "000", "0000", "000", TYPES[acct], "Y",
                                 to_julian(_dt.date(2019, 1, 1)), None, to_julian(created), UID["LPARK"]))
        return self.ccids[k]

    def je(self, period, source, category, preparer, day, lines, name=None, posted_days=1, status="P",
           rev_period=None, reversed_id=None, desc=None, created_hour=10, approval=None, parent_id=None):
        _, start, end, *_ = self.periods[period]
        eff = start.replace(day=min(day, end.day))
        h = self.next_h
        self.next_h += 1
        created = _dt.datetime(eff.year, eff.month, eff.day, created_hour, 5)
        posted = _dt.datetime.combine(eff, _dt.time(18, 0)) + _dt.timedelta(days=posted_days) if status == "P" else None
        total = round(sum(l[2] for l in lines), 2)
        self.batches.append((h, f"{source} {period} {h}", status, "A" if approval else None, None, total, period))
        self.headers.append((h, h, LEDGER, name or f"{category} {period} {h}", source, category, period, status, "A",
                             UID[preparer], to_julian(created), to_julian(posted) if posted else None,
                             "Y" if rev_period else "N", rev_period, reversed_id, desc or f"{category} {period}",
                             approval, total, "Y" if source in SLA else "N", CUR, to_julian(eff), parent_id))
        for n, (co, acct, dr, cr, ldesc, *seg) in enumerate(lines, 1):
            loc, prod = (seg + ["00000", "000"])[:2] if seg else ("00000", "000")
            self.lines.append((h, n, LEDGER, self.ccid(co, acct, loc, prod), period, to_julian(eff),
                               dr or None, cr or None, ldesc, status))
        return h


def build(path: str):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    if os.path.exists(path):
        os.remove(path)
    b = Builder()
    co_all = ["110", "120", "130", "140"]
    hist = [p for p in b.periods if p not in ("NOV-26", "DEC-26")]

    # opening balances (NOV-25)
    for co in co_all:
        b.je("NOV-25", "Manual", "Opening", "LPARK", 1,
             [(co, "1005", 1_000_000, 0, "Opening cash"), (co, "1410", 2_000_000, 0, "Opening inventory"),
              (co, "3000", 0, 3_000_000, "Opening equity")], desc="Opening balances")
    # FA cost of 1,200,000 added over time in company 110 (source Assets)
    b.je("NOV-25", "Assets", "Addition", "FA_INTERFACE", 15,
         [("110", "1510", 1_200_000, 0, "Asset additions"), ("110", "2010", 0, 1_200_000, "Asset additions AP")])

    # monthly activity
    for i, per in enumerate(hist):
        k = 1 + (i % 4) * 0.05
        for j, co in enumerate(co_all):
            rev = round(240_000 * k + j * 13_500, 2)
            b.je(per, "Receivables", "Invoices", "AR_INTERFACE", 12,
                 [(co, "1210", rev, 0, "Customer invoices"), (co, "5100", 0, rev, "Revenue")])
            b.je(per, "Receivables", "Trade Receipts", "AR_INTERFACE", 25,
                 [(co, "1005", rev, 0, "Customer receipts"), (co, "1210", 0, rev, "Customer receipts")])
            cogs = round(rev * 0.55, 2)
            b.je(per, "Cost Management", "Inventory relief", "INV_INTERFACE", 26,
                 [(co, "4100", cogs, 0, "Cost of sales"), (co, "1410", 0, cogs, "Inventory relief")])
            b.je(per, "Cost Management", "Receiving", "INV_INTERFACE", 8,
                 [(co, "1410", cogs, 0, "Receipts into stock"), (co, "2010", 0, cogs, "Supplier invoices")])
            b.je(per, "Payables", "Payments", "AP_INTERFACE", 28,
                 [(co, "2010", cogs, 0, "Supplier payments"), (co, "1005", 0, cogs, "Supplier payments")])
            exp = round(61_000 * k + j * 2_100, 2)
            b.je(per, "Payables", "Purchase Invoices", "AP_INTERFACE", 18,
                 [(co, "6100", exp, 0, "Operating expenses"), (co, "2410", 0, exp, "Accrued expenses")])
        # depreciation, company 110
        b.je(per, "Assets", "Depreciation", "FA_INTERFACE", 28,
             [("110", "7510", 20_000, 0, "Monthly depreciation"), ("110", "1590", 0, 20_000, "Monthly depreciation")])
        # payroll clearing 2150 (company 110): accrue and pay, nets to zero every month
        pairs = 17 if per == "OCT-26" else 3
        for w in range(pairs):
            amt = round(18_000 + (w * 731 + i * 97) % 5_000, 2)
            day = 3 + (w * 27) // max(pairs, 1)
            b.je(per, "Payroll", "Payroll", "GL_INTERFACE", day,
                 [("110", "6100", amt, 0, f"Payroll week {w + 1}"), ("110", "2150", 0, amt, f"Payroll accrual week {w + 1}")])
            b.je(per, "Payroll", "Payroll", "GL_INTERFACE", min(day + 2, 28),
                 [("110", "2150", amt, 0, f"Payroll paid week {w + 1}"), ("110", "1005", 0, amt, f"Payroll paid week {w + 1}")])

    # ── October findings ──────────────────────────────────────────────────
    acc = b.je("OCT-26", "Payroll", "Accrual", "GL_INTERFACE", 31,
               [("110", "6100", 48_200, 0, "Payroll accrual Oct"), ("110", "2150", 0, 48_200, "Payroll accrual Oct")],
               name="Payroll accrual OCT-26", rev_period="NOV-26", desc="Month-end payroll accrual, auto-reverse")
    b.je("OCT-26", "Manual", "Adjustment", "JSMITH", 30,
         [("110", "6100", 650, 0, "Adj"), ("110", "2150", 0, 650, "Adj"),
          ("110", "6100", 600, 0, "Bonus true-up"), ("110", "2150", 0, 600, "Bonus true-up"),
          ("110", "6100", 700, 0, "Misc"), ("110", "2150", 0, 700, "Misc")],
         name="JS adj 2150", posted_days=7, desc="Clearing adj", created_hour=22)
    b.je("NOV-26", "Payroll", "Accrual", "GL_INTERFACE", 1,
         [("110", "2150", 48_200, 0, "Reverse payroll accrual Oct"), ("110", "6100", 0, 48_200, "Reverse payroll accrual Oct")],
         name="Reverses Payroll accrual OCT-26", reversed_id=acc)
    b.je("OCT-26", "Receivables", "Trade Receipts", "AR_INTERFACE", 26,
         [("120", "1005", 12_500, 0, "Receipt 88412 Acme"), ("120", "1210", 0, 12_500, "Receipt 88412 Acme")],
         name="Receipts 26-OCT (2)", desc="Lockbox 26-OCT re-imported")
    b.je("OCT-26", "Payables", "Payments", "AP_INTERFACE", 29,
         [("130", "2010", 8_400, 0, "Payment 77120 Delta Supply"), ("130", "1005", 0, 8_400, "Payment 77120 Delta Supply")],
         name="Payments 29-OCT (rerun)", desc="Payment batch rerun")
    b.je("OCT-26", "Spreadsheet", "Adjustment", "KLEE", 30,
         [("140", "6100", 10_250, 0, "Accrual upload"), ("140", "2410", 0, 10_000, "Accrual upload")],
         name="Accruals upload 140", desc="ADI upload", posted_days=2)
    b.je("OCT-26", "Manual", "Adjustment", "JSMITH", 29,
         [("110", "1410", 3_000, 0, "Stock count adj"), ("110", "6100", 0, 3_000, "Stock count adj")],
         name="Inventory adj 110", desc="Stock count adjustment")
    b.je("OCT-26", "Manual", "Adjustment", "JSMITH", 31,
         [("110", "1510", 50_000, 0, "FA cost adj"), ("110", "2410", 0, 50_000, "FA cost adj")],
         name="FA cost true-up", desc="Capitalise install costs", posted_days=3)
    b.je("OCT-26", "Manual", "Adjustment", "JSMITH", 31,
         [("110", "7510", 1_000, 0, "Deprn adj"), ("110", "1590", 0, 1_000, "Deprn adj")],
         name="Deprn top-up", desc="Depreciation top-up")
    b.je("OCT-26", "Cost Management", "COGS recognition", "INV_INTERFACE", 27,
         [("130", "6100", 7_800, 0, "COGS freight"), ("130", "4190", 0, 7_800, "COGS clearing")],
         name="COGS recognition 130")
    b.je("OCT-26", "Receivables", "Sales invoices", "AR_INTERFACE", 22,
         [("130", "1210", 18_400, 0, "Invoice 30417"), ("130", "6100", 0, 18_400, "Invoice 30417 service revenue")],
         name="Sales invoices 130 manual rule")
    b.je("OCT-26", "Cost Management", "Inventory relief", "INV_INTERFACE", 27,
         [("110", "4100", 4_300, 0, "COGS west", "20100", "000"), ("110", "1410", 0, 4_300, "Inventory relief west"),
          ("110", "4100", 2_150, 0, "COGS product 310", "00000", "310"), ("110", "1410", 0, 2_150, "Inventory relief 310")],
         name="Inventory relief segment test")
    b.je("OCT-26", "Receivables", "Invoices", "AR_INTERFACE", 21,
         [("140", "1210", 9_900, 0, "Invoice 30388"), ("140", "5100", 0, 9_900, "Revenue product 420", "00000", "420")],
         name="Invoices 140 product")
    b.je("OCT-26", "Manual", "Adjustment", "LPARK", 15,
         [("110", "1005", 12_500_000, 0, "Capital injection"), ("110", "3000", 0, 12_500_000, "Capital injection")],
         name="Capital injection", desc="Capital injection from parent", approval="LPARK")
    b.je("OCT-26", "Assets", "Addition", "FA_INTERFACE", 20,
         [("110", "1510", 100_000, 0, "Asset additions Oct"), ("110", "2010", 0, 100_000, "Asset additions AP Oct")])

    # balances from posted actual lines
    hmap = {h[0]: h for h in b.headers}
    act = defaultdict(lambda: [0.0, 0.0])
    for (h, n, led, cc, per, eff, dr, cr, d, st) in b.lines:
        if hmap[h][7] == "P":
            a = act[(cc, per)]
            a[0] += dr or 0
            a[1] += cr or 0
    plist = list(b.periods.values())
    bal_rows = []
    for cc in sorted(set(c for c, _ in act)):
        run_dr = run_cr = 0.0
        started = False
        for (name, *_r) in plist:
            dr, cr = act.get((cc, name), (0.0, 0.0))
            if dr or cr:
                started = True
            if started:
                bal_rows.append((LEDGER, cc, CUR, name, "A", None, round(run_dr, 2), round(run_cr, 2),
                                 round(dr, 2), round(cr, 2)))
            run_dr += dr
            run_cr += cr

    con = sqlite3.connect(path)
    con.executescript(DDL)
    con.execute("INSERT INTO dual VALUES ('X')")
    con.execute("INSERT INTO gl_ledgers VALUES (?,?,?,?,?)", (LEDGER, "US Primary", CUR, "RICOH_CAL", 50388))
    con.executemany("INSERT INTO gl_period_statuses VALUES (101,?,?,?,?,?,?,?,?, 'N')",
                    [(LEDGER, n, to_julian(s), to_julian(e), ep, y, m, st) for (n, s, e, ep, y, m, st) in plist])
    con.executemany("INSERT INTO gl_code_combinations VALUES (" + ",".join("?" * 17) + ")", b.cc_rows)
    con.executemany("INSERT INTO gl_balances VALUES (?,?,?,?,?,?,?,?,?,?)", bal_rows)
    con.executemany("INSERT INTO gl_je_batches VALUES (?,?,?,?,?,?,?)", b.batches)
    con.executemany("INSERT INTO gl_je_headers VALUES (" + ",".join("?" * 22) + ")", b.headers)
    con.executemany("INSERT INTO gl_je_lines VALUES (?,?,?,?,?,?,?,?,?,?)", b.lines)
    con.executemany("INSERT INTO fnd_user VALUES (?,?)", list(USERS.items()))

    # Fixed Assets: book US CORP, category 1 -> cost 1510, reserve 1590, expense 7510
    oct_start = to_julian(_dt.date(2026, 10, 1))
    con.execute("INSERT INTO fa_category_books VALUES (1,'US CORP','1510','1590','7510')")
    con.execute("INSERT INTO fa_deprn_periods VALUES ('US CORP','OCT-26',24322,?,NULL)", (oct_start,))
    con.execute("INSERT INTO fa_deprn_periods VALUES ('US CORP','SEP-26',24321,?,?)",
                (to_julian(_dt.date(2026, 9, 1)), oct_start))
    dep_cc = b.ccids[("110", "7510", "00000", "000")]
    assets = [(1, "100231", 600_000, _dt.date(2025, 11, 15), 9_000), (2, "100232", 400_000, _dt.date(2025, 11, 15), 6_000),
              (3, "100233", 200_000, _dt.date(2025, 11, 15), 5_000), (4, "100391", 100_000, _dt.date(2026, 10, 20), 0)]
    for aid, num, cost, d, dep in assets:
        th = 7000 + aid
        con.execute("INSERT INTO fa_additions_b VALUES (?,?,1,?)", (aid, num, f"Production printer {num}"))
        con.execute("INSERT INTO fa_books VALUES (?,'US CORP',?,?,NULL,?)", (aid, cost, to_julian(d), th))
        con.execute("INSERT INTO fa_transaction_headers VALUES (?,?,'US CORP','ADDITION',?,?)",
                    (th, aid, to_julian(d), to_julian(_dt.datetime(d.year, d.month, d.day, 11))))
        con.execute("INSERT INTO fa_distribution_history VALUES (?,?,?)", (8000 + aid, aid, dep_cc))
        if dep:
            con.execute("INSERT INTO fa_deprn_detail VALUES ('US CORP',?,24322,?,?)", (aid, 8000 + aid, dep))
            con.execute("INSERT INTO fa_deprn_summary VALUES ('US CORP',?,24322,?)", (aid, dep * 12))
    con.commit()
    con.close()
