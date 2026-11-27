-- ============================================================================
-- GL Audit Agent | Reload RAC_GL_AUDIT_EVIDENCE_VARIANTS (after an accidental TRUNCATE)
-- Run as apps in SQL Developer with F5 (Run Script).
--   Part 1: the 33 revision-1 rows from 05_seed_evidence_signals.sql (only this table; the other
--           tables in 05 are NOT touched, so no unique-key errors from them)
--   Part 2: the 14 Vision revision-2 rows (same as 10_vision_coa_revision2.sql, evidence part)
-- Safe to run again: it first removes whatever revision 1 rows are there.
-- ============================================================================
SET DEFINE OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

-- The parent rows must exist (expect 13). If 0, reload 05_seed_evidence_signals.sql fully instead.
SELECT COUNT(*) AS evidence_queries FROM RAC_GL_AUDIT_EVIDENCE_QUERIES;

-- Part 1: revision 1 (seed)
DELETE FROM RAC_GL_AUDIT_EVIDENCE_VARIANTS WHERE REVISION_NO = 1;

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E1',
  'BASE',
  1,
  'Period lines',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jh.name AS journal, jh.je_source, jh.je_category,
       u.user_name AS preparer, jl.effective_date, jh.posted_date,
       jh.accrual_rev_flag, jh.accrual_rev_period_name,
       jl.accounted_dr, jl.accounted_cr, jl.description
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
LEFT   JOIN fnd_user u ON u.user_id = jh.created_by
WHERE  jl.ledger_id = :p_ledger_id
AND    jl.code_combination_id = :p_ccid
AND    jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
ORDER  BY GREATEST(NVL(jl.accounted_dr,0), NVL(jl.accounted_cr,0)) DESC'),
  'p_ccid, p_ledger_id, p_period',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E2',
  'BASE',
  1,
  'Look-back lines',
  TO_CLOB('SELECT p.period_name, jh.je_source, u.user_name AS preparer,
       COUNT(*) AS lines, SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) AS net
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_period_statuses p ON p.period_name = jl.period_name
                           AND p.ledger_id = jl.ledger_id AND p.application_id = 101
LEFT   JOIN fnd_user u ON u.user_id = jh.created_by
WHERE  jl.ledger_id = :p_ledger_id AND jl.code_combination_id = :p_ccid
AND    p.effective_period_num BETWEEN :p_period_num - 12 AND :p_period_num - 1
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
GROUP  BY p.period_name, jh.je_source, u.user_name'),
  'p_ccid, p_ledger_id, p_period_num',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E3',
  'BASE',
  1,
  'Next-period lines',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jh.name AS journal, jh.je_source, jh.je_category,
       jh.reversed_je_header_id, jl.effective_date, jh.status,
       jl.accounted_dr, jl.accounted_cr, jl.description
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.code_combination_id = :p_ccid
AND    jl.period_name = :p_next_period
AND    jh.actual_flag = ''A''
AND    jl.effective_date < :p_next_period_start + :p_window_days
ORDER  BY GREATEST(NVL(jl.accounted_dr,0), NVL(jl.accounted_cr,0)) DESC'),
  'p_ccid, p_ledger_id, p_next_period, p_next_period_start, p_window_days',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E4',
  'BASE',
  1,
  'Offset accounts',
  TO_CLOB('SELECT o.je_header_id, o.je_line_num, cc.segment1 AS company, cc.segment5 AS other_account,
       o.accounted_dr, o.accounted_cr
FROM   gl_je_lines o
JOIN   gl_code_combinations cc ON cc.code_combination_id = o.code_combination_id
WHERE  o.je_header_id IN (SELECT jl.je_header_id FROM gl_je_lines jl
                          WHERE  jl.ledger_id = :p_ledger_id
                          AND    jl.code_combination_id = :p_ccid
                          AND    jl.period_name = :p_period)
AND    o.code_combination_id <> :p_ccid'),
  'p_ccid, p_ledger_id, p_period',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E5',
  'BASE',
  1,
  'Account trend',
  TO_CLOB('SELECT p.period_name, p.effective_period_num,
       b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr AS closing_balance,
       b.period_net_dr - b.period_net_cr AS activity
FROM   gl_balances b
JOIN   gl_period_statuses p ON p.period_name = b.period_name
                           AND p.ledger_id = b.ledger_id AND p.application_id = 101
WHERE  b.ledger_id = :p_ledger_id AND b.code_combination_id = :p_ccid
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
AND    p.effective_period_num BETWEEN :p_period_num - 12 AND :p_period_num
ORDER  BY p.effective_period_num'),
  'p_ccid, p_ledger_currency, p_ledger_id, p_period_num',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E5',
  'COMPANY',
  1,
  'Company total trend',
  TO_CLOB('SELECT p.period_name, p.effective_period_num,
       SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS closing_balance,
       SUM(b.period_net_dr - b.period_net_cr) AS activity
FROM   gl_balances b
JOIN   gl_period_statuses p ON p.period_name = b.period_name
                           AND p.ledger_id = b.ledger_id AND p.application_id = 101
JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
WHERE  b.ledger_id = :p_ledger_id
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
AND    cc.segment1 = :p_group_value
AND    p.effective_period_num BETWEEN :p_period_num - 12 AND :p_period_num
GROUP  BY p.period_name, p.effective_period_num
ORDER  BY p.effective_period_num'),
  'p_group_value, p_ledger_currency, p_ledger_id, p_period_num',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E6',
  'BASE',
  1,
  'Whole journal',
  TO_CLOB('SELECT jh.je_header_id, jh.name AS journal, jh.je_source, jh.je_category, jh.description AS journal_description,
       cu.user_name AS preparer, jh.creation_date, jh.posted_date,
       jb.approval_status_code, jb.approver_employee_id, jh.attribute1 AS approval_attribute,
       jh.running_total_accounted_dr,
       jl.je_line_num, cc.segment1 AS company, cc.segment3 AS location, cc.segment5 AS account,
       cc.segment7 AS product, jl.accounted_dr, jl.accounted_cr, jl.description AS line_description
FROM   gl_je_headers jh
JOIN   gl_je_batches jb ON jb.je_batch_id = jh.je_batch_id
JOIN   gl_je_lines jl   ON jl.je_header_id = jh.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
LEFT   JOIN fnd_user cu ON cu.user_id = jh.created_by
WHERE  jh.je_header_id = :p_je_header_id
ORDER  BY jl.je_line_num'),
  'p_je_header_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E7',
  'COMPANY',
  1,
  'Accounts within the company',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account,
       SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS amount
FROM   gl_balances b
JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
AND    cc.segment1 = :p_group_value
GROUP  BY cc.segment1, cc.segment5
ORDER  BY ABS(SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr)) DESC'),
  'p_group_value, p_ledger_currency, p_ledger_id, p_period',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E7',
  'IC_PAIR',
  1,
  'Intercompany lines for the company pair',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment10 AS ic_company, cc.segment5 AS account,
       jh.name AS journal, jh.je_source, jl.effective_date,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_ic_accounts || '','', '','' || cc.segment5 || '','') > 0
AND   (cc.segment1 || ''-'' || cc.segment10 = :p_group_value
   OR  cc.segment10 || ''-'' || cc.segment1 = :p_group_value)
ORDER  BY ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) DESC'),
  'p_group_value, p_ledger_id, p_period, s_ic_accounts',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E7',
  'LEDGER_PAIR',
  1,
  'Lines behind a ledger difference',
  TO_CLOB('SELECT jl.ledger_id, jh.name AS journal, jh.je_source, jh.je_category, jl.effective_date,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id IN (:p_ledger_id, :s_target_ledger_id)
AND    jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    cc.segment1 || ''-'' || cc.segment5 = :p_group_value
ORDER  BY ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) DESC'),
  'p_group_value, p_ledger_id, p_period, s_target_ledger_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E7',
  'DIGIT',
  1,
  'Largest manual lines with that first digit',
  TO_CLOB('SELECT jh.name AS journal, jh.je_source, u.user_name AS preparer,
       cc.segment5 AS account, NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
LEFT   JOIN fnd_user u ON u.user_id = jh.created_by
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_manual_sources || '','', '','' || jh.je_source || '','') > 0
AND    SUBSTR(TO_CHAR(TRUNC(ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)))), 1, 1) = :p_group_value
AND    ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) >= 10
ORDER  BY ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) DESC'),
  'p_group_value, p_ledger_id, p_period, s_manual_sources',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E8',
  'BASE',
  1,
  'GL side split',
  TO_CLOB('SELECT CASE WHEN jh.je_from_sla_flag = ''Y'' THEN ''Fed by subledger'' ELSE ''Manual or other'' END AS part,
       jh.je_source, jh.je_category, jh.name AS journal,
       SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) AS amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    cc.segment5 = :p_account
AND   (:p_company IS NULL OR cc.segment1 = :p_company)
GROUP  BY CASE WHEN jh.je_from_sla_flag = ''Y'' THEN ''Fed by subledger'' ELSE ''Manual or other'' END,
          jh.je_source, jh.je_category, jh.name
ORDER  BY ABS(SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0))) DESC'),
  'p_account, p_company, p_ledger_id, p_period',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E9',
  'XLA_ENTRY',
  1,
  'Subledger journal entry',
  TO_CLOB('SELECT h.ae_header_id, h.application_id, h.accounting_date, h.period_name,
       h.accounting_entry_status_code, h.accounting_entry_type_code, h.gl_transfer_status_code,
       h.je_category_name, h.description, e.event_type_code, e.event_status_code, e.process_status_code,
       te.entity_code, te.transaction_number,
       l.ae_line_num, l.accounting_class_code, cc.segment1 AS company, cc.segment5 AS account,
       l.accounted_dr, l.accounted_cr
FROM   xla_ae_headers h
JOIN   xla_ae_lines l ON l.ae_header_id = h.ae_header_id AND l.application_id = h.application_id
JOIN   xla_events e   ON e.event_id = h.event_id AND e.application_id = h.application_id
JOIN   xla_transaction_entities te ON te.entity_id = e.entity_id AND te.application_id = e.application_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = l.code_combination_id
WHERE  h.ae_header_id = :p_item_id
ORDER  BY l.ae_line_num'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E9',
  'XLA_EVENT',
  1,
  'Subledger event and its errors',
  TO_CLOB('SELECT e.event_id, e.application_id, e.event_type_code, e.event_date,
       e.event_status_code, e.process_status_code,
       te.entity_code, te.transaction_number,
       er.message_number, er.encoded_msg
FROM   xla_events e
JOIN   xla_transaction_entities te ON te.entity_id = e.entity_id AND te.application_id = e.application_id
LEFT   JOIN xla_accounting_errors er ON er.event_id = e.event_id AND er.application_id = e.application_id
WHERE  e.event_id = :p_item_id'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E9',
  'PO_ACCRUAL',
  1,
  'Receipt accrual detail',
  TO_CLOB('SELECT r.po_distribution_id, r.last_receipt_date, r.last_invoice_dist_date,
       r.po_balance, r.ap_balance, r.write_off_balance,
       ph.segment1 AS po_number, pv.vendor_name
FROM   cst_reconciliation_summary r
JOIN   po_distributions_all pd ON pd.po_distribution_id = r.po_distribution_id
JOIN   po_headers_all ph       ON ph.po_header_id = pd.po_header_id
LEFT   JOIN po_vendors pv      ON pv.vendor_id = ph.vendor_id
WHERE  r.po_distribution_id = :p_item_id'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E9',
  'AR_RECEIPT',
  1,
  'Receipt and its applications',
  TO_CLOB('SELECT cr.cash_receipt_id, cr.receipt_number, cr.receipt_date, cr.amount, cr.status,
       ps.amount_due_remaining, ra.status AS application_status, ra.amount_applied, ra.apply_date,
       hp.party_name AS customer
FROM   ar_cash_receipts_all cr
JOIN   ar_payment_schedules_all ps ON ps.cash_receipt_id = cr.cash_receipt_id
LEFT   JOIN ar_receivable_applications_all ra ON ra.cash_receipt_id = cr.cash_receipt_id
LEFT   JOIN hz_cust_accounts ca ON ca.cust_account_id = cr.pay_from_customer
LEFT   JOIN hz_parties hp       ON hp.party_id = ca.party_id
WHERE  cr.cash_receipt_id = :p_item_id'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E9',
  'AP_INVOICE',
  1,
  'Invoice, holds and payments',
  TO_CLOB('SELECT ai.invoice_id, ai.invoice_num, ai.invoice_date, ai.gl_date, ai.invoice_amount,
       ai.payment_status_flag, pv.vendor_name,
       ps.due_date, ps.amount_remaining,
       h.hold_lookup_code, h.hold_reason, h.release_lookup_code
FROM   ap_invoices_all ai
JOIN   ap_payment_schedules_all ps ON ps.invoice_id = ai.invoice_id
LEFT   JOIN po_vendors pv ON pv.vendor_id = ai.vendor_id
LEFT   JOIN ap_holds_all h ON h.invoice_id = ai.invoice_id
WHERE  ai.invoice_id = :p_item_id'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E9',
  'CE_LINE',
  1,
  'Bank statement line',
  TO_CLOB('SELECT sl.statement_line_id, sh.statement_number, sh.statement_date, sh.bank_account_id,
       sl.line_number, sl.trx_date, sl.trx_type, sl.amount, sl.status, sl.trx_text, sl.bank_trx_number
FROM   ce_statement_lines sl
JOIN   ce_statement_headers sh ON sh.statement_header_id = sl.statement_header_id
WHERE  sl.statement_line_id = :p_item_id'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E9',
  'FUN_TRX',
  1,
  'Intercompany transaction',
  TO_CLOB('SELECT h.trx_id, h.trx_number, h.status, h.initiator_id, h.recipient_id,
       h.init_amount_dr, h.init_amount_cr, b.batch_number, b.gl_date, b.from_ledger_id
FROM   fun_trx_headers h
JOIN   fun_trx_batches b ON b.batch_id = h.batch_id
WHERE  h.trx_id = :p_item_id'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E10',
  'BATCH',
  1,
  'Batch and its journals',
  TO_CLOB('SELECT jb.je_batch_id, jb.name AS batch, jb.status, jb.approval_status_code, jb.posted_date,
       jh.name AS journal, jh.je_source, jh.je_category, jh.status AS journal_status,
       jh.running_total_accounted_dr, jh.running_total_accounted_cr
FROM   gl_je_batches jb
JOIN   gl_je_headers jh ON jh.je_batch_id = jb.je_batch_id
WHERE  jb.je_batch_id = :p_item_id'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E10',
  'PERIOD',
  1,
  'Period statuses for the ledger',
  TO_CLOB('SELECT ps.application_id, ps.period_name, ps.closing_status, ps.start_date, ps.end_date,
       ps.effective_period_num, ps.last_update_date, ps.last_updated_by
FROM   gl_period_statuses ps
WHERE  ps.ledger_id = :p_ledger_id
AND    ps.effective_period_num BETWEEN :p_period_num - 12 AND :p_period_num + 12
ORDER  BY ps.application_id, ps.effective_period_num'),
  'p_ledger_id, p_period_num',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E10',
  'PROGRAM',
  1,
  'Program run history',
  TO_CLOB('SELECT r.request_id, p.concurrent_program_name, r.phase_code, r.status_code,
       r.actual_start_date, r.actual_completion_date, r.completion_text, r.argument_text, u.user_name AS requested_by
FROM   fnd_concurrent_requests r
JOIN   fnd_concurrent_programs p ON p.concurrent_program_id = r.concurrent_program_id
                                AND p.application_id = r.program_application_id
LEFT   JOIN fnd_user u ON u.user_id = r.requested_by
WHERE  p.concurrent_program_name = (SELECT p2.concurrent_program_name
                                    FROM   fnd_concurrent_requests r2
                                    JOIN   fnd_concurrent_programs p2 ON p2.concurrent_program_id = r2.concurrent_program_id
                                                                     AND p2.application_id = r2.program_application_id
                                    WHERE  r2.request_id = :p_item_id)
AND    r.actual_start_date > SYSDATE - 10
ORDER  BY r.actual_start_date DESC'),
  'p_item_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E10',
  'FA_PERIOD',
  1,
  'Depreciation periods for the book',
  TO_CLOB('SELECT dp.book_type_code, dp.period_name, dp.period_counter, dp.deprn_run,
       dp.period_open_date, dp.period_close_date
FROM   fa_deprn_periods dp
WHERE  dp.book_type_code = (SELECT d2.book_type_code FROM fa_deprn_periods d2
                            WHERE  d2.period_counter = :p_item_id AND d2.period_name = :p_period
                            AND    ROWNUM = 1)
ORDER  BY dp.period_counter DESC'),
  'p_item_id, p_period',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E10',
  'TRANSLATION',
  1,
  'Translation statuses',
  TO_CLOB('SELECT ts.ledger_id, ts.target_currency, ts.period_name, ts.status, ts.last_update_date
FROM   gl_translation_statuses ts
WHERE  ts.ledger_id = :p_ledger_id
ORDER  BY ts.last_update_date DESC'),
  'p_ledger_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E10',
  'EXPECTED_JOURNAL',
  1,
  'The same entry in earlier periods',
  TO_CLOB('SELECT jh.period_name, jh.name AS journal, jh.je_source, jh.je_category, jh.status,
       jh.posted_date, jh.running_total_accounted_dr
FROM   gl_je_headers jh
WHERE  jh.ledger_id = :p_ledger_id AND jh.actual_flag = ''A''
AND   (:s_source IS NULL OR jh.je_source = :s_source)
AND   (:s_category IS NULL OR jh.je_category = :s_category)
AND    jh.period_name IN (SELECT ps.period_name FROM gl_period_statuses ps
                          WHERE  ps.ledger_id = :p_ledger_id AND ps.application_id = 101
                          AND    ps.effective_period_num BETWEEN :p_period_num - 3 AND :p_period_num + 1)
ORDER  BY jh.default_effective_date DESC'),
  'p_ledger_id, p_period_num, s_category, s_source',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E11',
  'ANY',
  1,
  'Any subledger',
  TO_CLOB('SELECT h.ae_header_id, h.accounting_date, h.event_type_code, h.description,
       h.gl_transfer_status_code,
       SUM(NVL(l.accounted_dr,0) - NVL(l.accounted_cr,0)) AS amount
FROM   xla_ae_headers h
JOIN   xla_ae_lines l ON l.ae_header_id = h.ae_header_id AND l.application_id = h.application_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = l.code_combination_id
WHERE  h.ledger_id = :p_ledger_id AND h.period_name = :p_period
AND    h.application_id = :s_application_id
AND    cc.segment5 = :p_account
GROUP  BY h.ae_header_id, h.accounting_date, h.event_type_code, h.description, h.gl_transfer_status_code
ORDER  BY ABS(SUM(NVL(l.accounted_dr,0) - NVL(l.accounted_cr,0))) DESC'),
  'p_account, p_ledger_id, p_period, s_application_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E11',
  'FA',
  1,
  'Fixed Assets',
  TO_CLOB('SELECT th.transaction_header_id, th.transaction_type_code, th.transaction_date_entered,
       ad.asset_number, ad.description, bk.cost
FROM   fa_transaction_headers th
JOIN   fa_additions_b ad ON ad.asset_id = th.asset_id
JOIN   fa_books bk        ON bk.transaction_header_id_in = th.transaction_header_id
JOIN   fa_deprn_periods dp ON dp.book_type_code = th.book_type_code AND dp.period_name = :p_period
WHERE  th.book_type_code = :s_book
AND    th.date_effective BETWEEN dp.period_open_date AND NVL(dp.period_close_date, SYSDATE)
ORDER  BY ABS(bk.cost) DESC'),
  'p_period, s_book',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E11',
  'AP',
  1,
  'Payables',
  TO_CLOB('SELECT ai.invoice_id, ai.invoice_num, ai.invoice_date, ai.gl_date, ai.invoice_amount, ps.amount_remaining
FROM   ap_invoices_all ai
JOIN   ap_payment_schedules_all ps ON ps.invoice_id = ai.invoice_id
JOIN   gl_code_combinations cc     ON cc.code_combination_id = ai.accts_pay_code_combination_id
WHERE  ai.org_id = :s_org_id AND cc.segment5 = :p_account
AND    ai.gl_date BETWEEN :p_period_start AND :p_period_end
ORDER  BY ABS(ai.invoice_amount) DESC'),
  'p_account, p_period_end, p_period_start, s_org_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E11',
  'AR',
  1,
  'Receivables',
  TO_CLOB('SELECT ps.trx_number, ps.class, ps.gl_date, ps.acctd_amount_due_original, ps.acctd_amount_due_remaining
FROM   ar_payment_schedules_all ps
WHERE  ps.org_id = :s_org_id
AND    ps.gl_date BETWEEN :p_period_start AND :p_period_end
ORDER  BY ABS(ps.acctd_amount_due_original) DESC'),
  'p_period_end, p_period_start, s_org_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E11',
  'INV',
  1,
  'Inventory',
  TO_CLOB('SELECT mta.transaction_id, mta.transaction_date, mta.inventory_item_id,
       mta.base_transaction_value
FROM   mtl_transaction_accounts mta
JOIN   gl_code_combinations cc ON cc.code_combination_id = mta.reference_account
WHERE  mta.organization_id = :s_organization_id
AND    mta.accounting_line_type = 1
AND    cc.segment5 = :p_account
AND    mta.transaction_date >= :p_period_start
AND    mta.transaction_date <  :p_period_end + 1
ORDER  BY ABS(mta.base_transaction_value) DESC'),
  'p_account, p_period_end, p_period_start, s_organization_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E11',
  'PO',
  1,
  'Purchasing',
  TO_CLOB('SELECT r.po_distribution_id, r.last_receipt_date,
       NVL(r.po_balance,0) + NVL(r.ap_balance,0) + NVL(r.write_off_balance,0) AS open_amount
FROM   cst_reconciliation_summary r
JOIN   gl_code_combinations cc ON cc.code_combination_id = r.accrual_account_id
WHERE  r.operating_unit_id = :s_org_id AND cc.segment5 = :p_account
ORDER  BY ABS(NVL(r.po_balance,0) + NVL(r.ap_balance,0) + NVL(r.write_off_balance,0)) DESC'),
  'p_account, s_org_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E12',
  'BASE',
  1,
  'Budget history',
  TO_CLOB('SELECT p.period_name, p.effective_period_num,
       SUM(CASE WHEN b.actual_flag = ''A'' THEN b.period_net_dr - b.period_net_cr END) AS actual_amount,
       SUM(CASE WHEN b.actual_flag = ''B'' AND b.budget_version_id = :s_budget_version_id THEN b.period_net_dr - b.period_net_cr END) AS budget_amount
FROM   gl_balances b
JOIN   gl_period_statuses p ON p.period_name = b.period_name
                           AND p.ledger_id = b.ledger_id AND p.application_id = 101
WHERE  b.ledger_id = :p_ledger_id AND b.code_combination_id = :p_ccid
AND    b.currency_code = :p_ledger_currency
AND    p.effective_period_num BETWEEN :p_period_num - 12 AND :p_period_num
GROUP  BY p.period_name, p.effective_period_num
ORDER  BY p.effective_period_num'),
  'p_ccid, p_ledger_currency, p_ledger_id, p_period_num, s_budget_version_id',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E13',
  'BASE',
  1,
  'Combination details',
  TO_CLOB('SELECT cc.code_combination_id, cc.segment1 AS company, cc.segment2 AS business_unit, cc.segment3 AS location,
       cc.segment4 AS department, cc.segment5 AS account, cc.segment6 AS channel, cc.segment7 AS product,
       cc.segment8 AS affiliate, cc.segment9 AS project, cc.segment10 AS intracompany,
       cc.account_type, cc.enabled_flag, cc.start_date_active, cc.end_date_active,
       cc.creation_date, u.user_name AS created_by_user,
       (SELECT MIN(jl.effective_date) FROM gl_je_lines jl WHERE jl.code_combination_id = cc.code_combination_id) AS first_used,
       (SELECT MAX(jl.effective_date) FROM gl_je_lines jl WHERE jl.code_combination_id = cc.code_combination_id) AS last_used
FROM   gl_code_combinations cc
LEFT   JOIN fnd_user u ON u.user_id = cc.created_by
WHERE  cc.code_combination_id = :p_ccid'),
  'p_ccid',
  'IN_TEST',
  'N', 'SEED', SYSDATE, 'SEED', SYSDATE);

-- Part 2: Vision revision 2 (skips rows that already exist)
INSERT INTO RAC_GL_AUDIT_EVIDENCE_VARIANTS (EVIDENCE_CODE, VARIANT_KEY, REVISION_NO, NAME, SQL_TEXT, BINDS, STATUS, AUTO_TEST_PASSED, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
SELECT v.EVIDENCE_CODE,
       v.VARIANT_KEY,
       2,
       v.NAME,
       REGEXP_REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(v.SQL_TEXT, 'cc.segment10', '#S10#'), 'cc.segment1', '#S1#'), 'cc.segment2', '#S2#'), 'cc.segment3', '#S3#'), 'cc.segment4', '#S4#'), 'cc.segment5', '#S5#'), 'cc.segment6', '#S6#'), 'cc.segment7', '#S7#'), 'cc.segment8', '#S8#'), 'cc.segment9', '#S9#'), '#S1#', 'cc.segment1'), '#S2#', 'CAST(NULL AS VARCHAR2(25))'), '#S3#', 'CAST(NULL AS VARCHAR2(25))'), '#S4#', 'cc.segment2'), '#S5#', 'cc.segment3'), '#S6#', 'CAST(NULL AS VARCHAR2(25))'), '#S7#', 'CAST(NULL AS VARCHAR2(25))'), '#S8#', 'CAST(NULL AS VARCHAR2(25))'), '#S9#', 'CAST(NULL AS VARCHAR2(25))'), '#S10#', 'cc.segment4'),
         '(cc\.code_combination_id = (b|cur|nowb|act)\.code_combination_id)', '\1 AND cc.summary_flag = ''N'''),
       v.BINDS,
       'IN_TEST',
       'N',
       'GAPBLUE_VISION',
       SYSDATE,
       'GAPBLUE_VISION',
       SYSDATE
FROM   RAC_GL_AUDIT_EVIDENCE_VARIANTS v
WHERE  v.REVISION_NO = 1
AND    INSTR(v.SQL_TEXT, 'cc.segment') > 0
AND    NOT EXISTS (SELECT 1 FROM RAC_GL_AUDIT_EVIDENCE_VARIANTS x WHERE x.EVIDENCE_CODE = v.EVIDENCE_CODE AND x.VARIANT_KEY = v.VARIANT_KEY AND x.REVISION_NO = 2);

COMMIT;

-- Expect 33 revision-1 rows and 14 revision-2 rows
SELECT revision_no, status, COUNT(*) AS cnt
FROM   RAC_GL_AUDIT_EVIDENCE_VARIANTS
GROUP  BY revision_no, status
ORDER  BY revision_no;
