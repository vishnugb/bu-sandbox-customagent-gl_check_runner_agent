-- ============================================================================
-- GL Audit Agent | 05 Seed evidence queries, signals and their links to kinds of problem
-- Run in the schema that will own the RAC_GL_AUDIT_* tables (no schema prefix). Oracle 11.2 or later. Generated 24-Nov-2026.
-- All account numbers, books and limits in check settings are SAMPLE values.
-- ============================================================================
SET DEFINE OFF
SET SQLBLANKLINES ON
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E1',
  'Period lines',
  'Every posted line on the account in the period, with source, category, journal, preparer and dates, largest first',
  'acct,line',
  2000,
  'Above the cap, lines are summarised by source and preparer',
  'GL_JE_LINES, GL_JE_HEADERS, FND_USER',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E2',
  'Look-back lines',
  'The same account over the last 12 periods, summarised by period, source and preparer',
  'acct',
  500,
  'Summarised by design',
  'GL_JE_LINES, GL_JE_HEADERS, GL_PERIOD_STATUSES, FND_USER',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E3',
  'Next-period lines',
  'Lines on the account in the first days of the next period, including reversals of this period''s journals',
  'acct',
  500,
  'Largest first',
  'GL_JE_LINES, GL_JE_HEADERS',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E4',
  'Offset accounts',
  'For each journal on the account this period, the lines on the other accounts (the Check Runner keeps the largest opposite-side line per journal)',
  'acct',
  1000,
  'Largest opposite line per journal',
  'GL_JE_LINES, GL_CODE_COMBINATIONS',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E5',
  'Balance trend',
  'Closing balance and activity for the last 12 periods (for one account, or a company total)',
  'acct,group',
  13,
  'None needed',
  'GL_BALANCES, GL_PERIOD_STATUSES, GL_CODE_COMBINATIONS',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E6',
  'Whole journal',
  'All lines of the flagged journal, with description, preparer, approver, approval status and dates',
  'line',
  500,
  'All lines',
  'GL_JE_HEADERS, GL_JE_BATCHES, GL_JE_LINES, GL_CODE_COMBINATIONS, FND_USER',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E7',
  'Group breakdown',
  'The accounts, company pairs, ledgers or lines that make up a group total, largest first',
  'group',
  500,
  'Largest first',
  'GL_BALANCES, GL_JE_LINES, GL_JE_HEADERS, GL_CODE_COMBINATIONS, FND_USER',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E8',
  'Subledger vs GL breakdown',
  'The GL side of a control-account difference split into subledger-fed and manual lines this period, by journal',
  'sldiff',
  500,
  'Largest first',
  'GL_JE_LINES, GL_JE_HEADERS, GL_CODE_COMBINATIONS',
  'Uses GL_JE_HEADERS.JE_FROM_SLA_FLAG; if blank in Ricoh data, split by source instead.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E9',
  'Subledger item detail',
  'The subledger entry, event, open item, bank line or intercompany transaction behind the exception, with status, age and any error',
  'slitem,sldiff',
  200,
  'All rows',
  'XLA_AE_HEADERS, XLA_AE_LINES, XLA_EVENTS, XLA_TRANSACTION_ENTITIES, XLA_ACCOUNTING_ERRORS, CST_RECONCILIATION_SUMMARY, PO_*, AR_*, AP_*, CE_*, FUN_*, HZ_*',
  'One version per item kind; PO, AR, AP, CE and FUN versions should be confirmed against Ricoh data during the first test run.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E10',
  'Close item detail',
  'The batch, period, program run, depreciation period, translation status or expected journal behind a close exception',
  'close',
  200,
  'All rows',
  'GL_JE_BATCHES, GL_JE_HEADERS, GL_PERIOD_STATUSES, FND_CONCURRENT_REQUESTS, FND_CONCURRENT_PROGRAMS, FA_DEPRN_PERIODS, GL_TRANSLATION_STATUSES',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E11',
  'Subledger detail',
  'The subledger transactions behind a control-account difference, largest first (assets added or retired, invoices, receipts, inventory transactions, receipts not invoiced)',
  'sldiff',
  500,
  'Largest first',
  'XLA_AE_HEADERS, XLA_AE_LINES, FA_*, AP_*, AR_*, MTL_TRANSACTION_ACCOUNTS, CST_RECONCILIATION_SUMMARY',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E12',
  'Budget history',
  'Actual and budget activity for the account over the last 12 periods',
  'acct',
  13,
  'None needed',
  'GL_BALANCES, GL_PERIOD_STATUSES',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_EVIDENCE_QUERIES (EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, TABLES_USED, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'E13',
  'Account combination details',
  'The combination behind the exception: segments, type, enabled and end dates, who created it and when, first and last use',
  'acct,line',
  1,
  'One row',
  'GL_CODE_COMBINATIONS, GL_JE_LINES, FND_USER',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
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
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'E1',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'E2',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'E3',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'E4',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'E5',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'E13',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'E6',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'E1',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'E13',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'group',
  'E7',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'group',
  'E5',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'sldiff',
  'E8',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'sldiff',
  'E11',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'sldiff',
  'E9',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'slitem',
  'E9',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_EVIDENCE (SHAPE_CODE, EVIDENCE_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'close',
  'E10',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S1',
  'Reverses or clears next period',
  'Same amount, opposite side, in the first days of next period; or the journal is flagged to reverse next period. Values: Reversed, Scheduled, No, Unknown.',
  'acct,group',
  's01_reverses_next_period',
  '{"window_days":10,"match_pct":1}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S1',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S1',
  'E3', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S2',
  'Manual journal',
  'The source is on the manual-sources list',
  'acct,line',
  's02_manual_journal',
  '{"manual_sources":"Manual,Spreadsheet,ADI"}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S2',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S2',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S3',
  'Unusual preparer',
  'The preparer posted to this account in fewer than 2 of the last 12 periods',
  'acct,line',
  's03_unusual_preparer',
  '{"min_periods":2}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S3',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S3',
  'E2', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S4',
  'Unusual source for this account',
  'The source posted here in fewer than 2 of the last 12 periods',
  'acct',
  's04_unusual_source',
  '{"min_periods":2}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S4',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S4',
  'E2', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S5',
  'Unusual offset account',
  'The other side of the journal is rarely paired with this account',
  'acct',
  's05_unusual_offset',
  '{"min_periods":2}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S5',
  'E4', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S5',
  'E2', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S6',
  'Repeats monthly',
  'A similar amount (within 5%) in at least 3 of the last 12 periods',
  'acct',
  's06_repeats_monthly',
  '{"match_pct":5,"min_periods":3}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S6',
  'E2', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S6',
  'E5', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S7',
  'Round amount',
  'Amount ends in 000 and is above 10,000',
  'acct,line',
  's07_round_amount',
  '{"round_to":1000,"min_amount":10000}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S7',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S7',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S8',
  'Posted late',
  'Posted after period end plus allowed days',
  'acct,line',
  's08_posted_late',
  '{"days_allowed":3}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S8',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S8',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S9',
  'One line explains it',
  'One line is at least 80% of the amount flagged',
  'acct',
  's09_one_line_explains',
  '{"share_pct":80}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S9',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S10',
  'New this period',
  'No balance at the end of the previous period',
  'acct',
  's10_new_this_period',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S10',
  'E5', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S11',
  'Same person prepared and approved',
  'Preparer and approver are the same user',
  'line',
  's11_same_preparer_approver',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S11',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S12',
  'Unusual account pairing',
  'This source or category rarely posts to this account',
  'line',
  's12_unusual_pairing',
  '{"min_periods":2}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S12',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S12',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S13',
  'First time this combination is used',
  'The account combination, or source and account, is new in 12 periods',
  'line',
  's13_first_use',
  '{"lookback":12}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S13',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S13',
  'E13', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S14',
  'Same pattern in earlier periods',
  'The same kind of line appeared in earlier periods',
  'line',
  's14_same_pattern_before',
  '{"lookback":12}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S14',
  'E1', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S14',
  'E2', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S15',
  'One part explains it',
  'One account, company or journal is at least 80% of the group amount',
  'group',
  's15_one_part_explains',
  '{"share_pct":80}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S15',
  'E7', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S16',
  'New this period (group)',
  'The group was within limits at the end of the previous period',
  'group',
  's16_group_new',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S16',
  'E5', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S17',
  'Matches a known difference',
  'The amount equals a known rounding or translation difference',
  'group',
  's17_known_difference',
  '{"known_amounts":""}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S17',
  'E7', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S18',
  'Difference equals manual lines',
  'Manual lines on the control account add up to the difference',
  'sldiff',
  's18_diff_equals_manual',
  '{"match_pct":1}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S18',
  'E8', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S19',
  'Difference equals entries not transferred or posted',
  'Subledger entries not yet in, or not posted to, the GL add up to the difference',
  'sldiff',
  's19_diff_equals_untransferred',
  '{"match_pct":1}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S19',
  'E8', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S19',
  'E9', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S20',
  'Difference clears next period',
  'The difference is gone in the first days of next period',
  'sldiff',
  's20_diff_clears',
  '{"window_days":10}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S20',
  'E8', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S21',
  'Same difference last period',
  'The same difference existed at the end of the previous period',
  'sldiff',
  's21_same_diff_last_period',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S21',
  'RUN_HISTORY', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S22',
  'Older than the limit',
  'The item is older than the check''s day limit',
  'slitem',
  's22_older_than_limit',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S22',
  'E9', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S23',
  'Error message present',
  'The item carries an error message',
  'slitem',
  's23_error_present',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S23',
  'E9', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S24',
  'Flagged in the last run too',
  'The same item was an exception in the last run',
  'slitem,close',
  's24_flagged_last_run',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S24',
  'RUN_HISTORY', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S25',
  'Matching item found',
  'A matching invoice, receipt, entry, bank transaction or program run exists',
  'slitem',
  's25_matching_item',
  '{"match_pct":1}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S25',
  'E9', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S26',
  'Failed again after a rerun',
  'The batch or program was rerun and failed again',
  'close',
  's26_failed_after_rerun',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S26',
  'E10', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S27',
  'Blocks the close',
  'Other close steps or checks wait on this item',
  'close',
  's27_blocks_close',
  '{}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S27',
  'E10', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S28',
  'Known error with a standard fix',
  'The error text matches one with a documented fix',
  'close',
  's28_known_error',
  '{"known_errors":""}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S28',
  'E10', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S29',
  'Outside working hours',
  'Created or posted at a weekend or outside working hours',
  'line',
  's29_outside_hours',
  '{"start_hour":7,"end_hour":20}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S29',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S30',
  'Just under an approval limit',
  'Journal total is within the band below an approval limit',
  'line',
  's30_under_limit',
  '{"limit":50000,"band_pct":5}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S30',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S31',
  'Missing or generic description',
  'The journal or line has no description or a generic one',
  'line',
  's31_generic_description',
  '{"min_length":10,"generic_words":"ADJ,MISC,TEST"}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S31',
  'E6', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S32',
  'Within budget',
  'The actual is within the budget band for the period',
  'acct',
  's32_within_budget',
  '{"band_pct":10}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S32',
  'E12', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S33',
  'Combination created recently',
  'The account combination was created in the last 3 periods',
  'acct,line',
  's33_new_combination',
  '{"periods":3}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S33',
  'E13', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNALS (SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S34',
  'Usually posted every period',
  'The same entry was posted in each of the last 3 periods',
  'close',
  's34_usually_posted',
  '{"periods":3}',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SIGNAL_EVIDENCE (SIGNAL_CODE, EVIDENCE_CODE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S34',
  'E10', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S1',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'group',
  'S1',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S2',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S2',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S3',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S3',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S4',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S5',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S6',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S7',
  7, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S7',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S8',
  8, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S8',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S9',
  9, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S10',
  10, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S11',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S12',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S13',
  7, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S14',
  8, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'group',
  'S15',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'group',
  'S16',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'group',
  'S17',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'sldiff',
  'S18',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'sldiff',
  'S19',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'sldiff',
  'S20',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'sldiff',
  'S21',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'slitem',
  'S22',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'slitem',
  'S23',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'slitem',
  'S24',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'close',
  'S24',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'slitem',
  'S25',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'close',
  'S26',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'close',
  'S27',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'close',
  'S28',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S29',
  9, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S30',
  10, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S31',
  11, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S32',
  11, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'acct',
  'S33',
  12, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'line',
  'S33',
  12, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_SHAPE_SIGNALS (SHAPE_CODE, SIGNAL_CODE, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'close',
  'S34',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);

COMMIT;
