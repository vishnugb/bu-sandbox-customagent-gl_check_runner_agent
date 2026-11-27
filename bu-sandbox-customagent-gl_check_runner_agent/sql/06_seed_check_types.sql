-- ============================================================================
-- GL Audit Agent | 06 Seed check types, variants (stored SQL), settings, test cases and resolved evidence
-- Run in the schema that will own the RAC_GL_AUDIT_* tables (no schema prefix). Oracle 11.2 or later. Generated 24-Nov-2026.
-- All account numbers, books and limits in check settings are SAMPLE values.
-- ============================================================================
SET DEFINE OFF
SET SQLBLANKLINES ON
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  'Balance should be zero',
  'B',
  'acct',
  'Accounts whose closing balance is not zero (clearing, suspense, rounding, transit accounts)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  'BASE',
  1,
  'Balance should be zero',
  NULL,
  NULL,
  'Accounts whose closing balance is not zero (clearing, suspense, rounding, transit accounts)',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, b.code_combination_id AS ccid,
       b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr AS exception_amount
FROM   gl_balances b
JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
AND    ABS(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) > :p_tolerance
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac')
   || TO_CLOB('_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind')
   || TO_CLOB(' = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, p_tolerance',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  1,
  'Clearing account 2150 with balance 0.00',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  2,
  'Clearing account 2150 with balance 1,950.00',
  'Flagged, 1,950.00', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  3,
  'Balance 0.40 with tolerance 1.00',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  4,
  'Account outside the check scope with a balance',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  'Balance on the wrong side',
  'B',
  'acct',
  'Accounts that end the period opposite to their normal side (assets and expenses debit; liabilities, equity and revenue credit)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  'BASE',
  1,
  'Balance on the wrong side',
  NULL,
  NULL,
  'Accounts that end the period opposite to their normal side (assets and expenses debit; liabilities, equity and revenue credit)',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, b.code_combination_id AS ccid,
       b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr AS exception_amount
FROM   gl_balances b
JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
AND  ((:s_side = ''DR'' AND b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr < -:p_tolerance)
  OR  (:s_side = ''CR'' AND b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr >  :p_tolerance))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.i')
   || TO_CLOB('nclude_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audi')
   || TO_CLOB('t_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_side',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  's_side',
  'Expected side',
  'DROPDOWN',
  'DR,CR',
  'Y',
  NULL,
  'The side the balance should be on',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  1,
  'Asset account with debit 5,000.00, expected side DR',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  2,
  'Asset account with credit 18,400.00, expected side DR',
  'Flagged, -18,400.00', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  3,
  'Credit of 60.00 with tolerance 100.00',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B03',
  'Group nets to zero',
  'B',
  'group',
  'A company, business unit or ledger whose balances do not add up to zero',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B03',
  'BASE',
  1,
  'Group nets to zero',
  NULL,
  NULL,
  'A company, business unit or ledger whose balances do not add up to zero',
  TO_CLOB('SELECT CASE :s_group_by WHEN ''COMPANY'' THEN cc.segment1
                         WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         ELSE TO_CHAR(b.ledger_id) END AS group_value,
       SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS exception_amount
FROM   gl_balances b
JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM ')
   || TO_CLOB('rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scop')
   || TO_CLOB('e_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))
GROUP  BY CASE :s_group_by WHEN ''COMPANY'' THEN cc.segment1
                           WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                           ELSE TO_CHAR(b.ledger_id) END
HAVING ABS(SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr)) > :p_tolerance'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_group_by',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B03',
  's_group_by',
  'Group by',
  'DROPDOWN',
  'COMPANY,BUSINESS_UNIT,LEDGER',
  'Y',
  'COMPANY',
  'What must net to zero',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B03',
  1,
  'Company 110 nets to 0.00',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B03',
  2,
  'Company 120 nets to 250.00',
  'Flagged, 250.00', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  'Above or below a limit',
  'B',
  'acct',
  'Balances over a maximum or under a minimum',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  'BASE',
  1,
  'Above or below a limit',
  NULL,
  NULL,
  'Balances over a maximum or under a minimum',
  TO_CLOB('SELECT company, account, ccid, exception_amount FROM (
  SELECT cc.segment1 AS company, cc.segment5 AS account, b.code_combination_id AS ccid,
         b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr AS exception_amount
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
           ')
   || TO_CLOB('         WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BE')
   || TO_CLOB('TWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))
)
WHERE  exception_amount > NVL(:s_max, exception_amount)
OR     exception_amount < NVL(:s_min, exception_amount)'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, s_max, s_min',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  's_min',
  'Minimum',
  'AMOUNT',
  NULL,
  'N',
  NULL,
  'Flag balances below this',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  's_max',
  'Maximum',
  'AMOUNT',
  NULL,
  'N',
  NULL,
  'Flag balances above this',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  1,
  'Petty cash 2,600.00 with maximum 2,500.00',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  2,
  'Petty cash 2,400.00',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  'Big change vs prior period',
  'B',
  'acct',
  'Balance or activity that moved more than a % and an amount compared with a prior period',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  'BASE',
  1,
  'Big change vs prior period',
  NULL,
  NULL,
  'Balance or activity that moved more than a % and an amount compared with a prior period',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, cur.code_combination_id AS ccid,
       DECODE(:s_measure, ''BALANCE'', cur.begin_balance_dr - cur.begin_balance_cr + cur.period_net_dr - cur.period_net_cr, cur.period_net_dr - cur.period_net_cr) AS this_period,
       DECODE(:s_measure, ''BALANCE'', prv.begin_balance_dr - prv.begin_balance_cr + prv.period_net_dr - prv.period_net_cr, prv.period_net_dr - prv.period_net_cr) AS compare_period,
       DECODE(:s_measure, ''BALANCE'', cur.begin_balance_dr - cur.begin_balance_cr + cur.period_net_dr - cur.period_net_cr, cur.period_net_dr - cur.period_net_cr)
     - DECODE(:s_measure, ''BALANCE'', prv.begin_balance_dr - prv.begin_balance_cr + prv.period_net_dr - prv.period_net_cr, prv.period_net_dr - prv.period_net_cr) AS exception_amount
FROM   gl_balances cur
JOIN   gl_balances prv ON prv.code_combination_id = cur.code_combination_id
                      AND prv.ledger_id = cur.ledger_id
                      AND prv.currency_code = cur.currency')
   || TO_CLOB('_code
                      AND prv.actual_flag = ''A''
                      AND prv.period_name = :p_compare_period
JOIN   gl_code_combinations cc ON cc.code_combination_id = cur.code_combination_id
WHERE  cur.ledger_id = :p_ledger_id AND cur.period_name = :p_period
AND    cur.actual_flag = ''A'' AND cur.currency_code = :p_ledger_currency
AND    ABS(DECODE(:s_measure, ''BALANCE'', cur.begin_balance_dr - cur.begin_balance_cr + cur.period_net_dr - cur.period_net_cr, cur.period_net_dr - cur.period_net_cr)
         - DECODE(:s_measure, ''BALANCE'', prv.begin_balance_dr - prv.begin_balance_cr + prv.period_net_dr - prv.period_net_cr, prv.period_net_dr - prv.period_net_cr)) > :s_min_amount
AND    ABS(DECODE(:s_measure, ''BALANCE'', cur.begin_balance_dr - cur.begin_balance_cr + cur.period_net_dr - cur.period_net_cr, cur.period_net_dr - cur.period_net_cr)
         - DECODE(:s_measure, ''BALANCE'', prv.begin_balance_dr - prv.begin_balance_cr + prv.period_net_dr - prv.period_net_cr, prv.period_net_dr - prv')
   || TO_CLOB('.period_net_cr))
         > ABS(DECODE(:s_measure, ''BALANCE'', prv.begin_balance_dr - prv.begin_balance_cr + prv.period_net_dr - prv.period_net_cr, prv.period_net_dr - prv.period_net_cr)) * :s_change_pct / 100
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
   ')
   || TO_CLOB('               AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_compare_period, p_ledger_currency, p_ledger_id, p_period, s_change_pct, s_measure, s_min_amount',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  's_measure',
  'Measure',
  'DROPDOWN',
  'ACTIVITY,BALANCE',
  'Y',
  'ACTIVITY',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  's_compare',
  'Compare with',
  'DROPDOWN',
  'LAST_PERIOD,SAME_PERIOD_LAST_YEAR',
  'Y',
  'LAST_PERIOD',
  'The app works out :p_compare_period',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  's_change_pct',
  'Change %',
  'NUMBER',
  NULL,
  'Y',
  '10',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  NULL,
  'Both % and amount must be exceeded',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  1,
  'Revenue activity 1.2m vs 1.0m, 10% and 100,000.00',
  'Flagged, 200,000.00', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  2,
  'Revenue activity 1.05m vs 1.0m',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  'Aged balance',
  'B',
  'acct',
  'Balances that have not cleared for N days (same sign as at the aged period end)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  'BASE',
  1,
  'Aged balance',
  NULL,
  NULL,
  'Balances that have not cleared for N days (same sign as at the aged period end)',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, nowb.code_combination_id AS ccid,
       nowb.begin_balance_dr - nowb.begin_balance_cr + nowb.period_net_dr - nowb.period_net_cr AS exception_amount
FROM   gl_balances nowb
JOIN   gl_balances oldb ON oldb.code_combination_id = nowb.code_combination_id
                       AND oldb.ledger_id = nowb.ledger_id
                       AND oldb.currency_code = nowb.currency_code
                       AND oldb.actual_flag = ''A''
                       AND oldb.period_name = :p_aged_period
JOIN   gl_code_combinations cc ON cc.code_combination_id = nowb.code_combination_id
WHERE  nowb.ledger_id = :p_ledger_id AND nowb.period_name = :p_period
AND    nowb.actual_flag = ''A'' AND nowb.currency_code = :p_ledger_currency
AND    SIGN(nowb.begin_balance_dr - nowb.begin_balance_cr + nowb.period_net_dr - nowb.period_net_cr) = SIGN(oldb.begin_balance_dr - oldb.begin_balance_cr + oldb.period_net_dr - oldb.period_net_cr)
AND    ABS(nowb.begin_balance_d')
   || TO_CLOB('r - nowb.begin_balance_cr + nowb.period_net_dr - nowb.period_net_cr) > :p_tolerance
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_')
   || TO_CLOB('check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_aged_period, p_check_code, p_ledger_currency, p_ledger_id, p_period, p_tolerance',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  's_days',
  'Older than (days)',
  'NUMBER',
  NULL,
  'Y',
  '90',
  'The app works out :p_aged_period',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  1,
  'Suspense balance 900.00 now and 900.00 three months ago',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  2,
  'Balance cleared in between',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B07',
  'Two balances should agree',
  'B',
  'group',
  'Two groups of GL accounts that should match (same or opposite sign), by company',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B07',
  'BASE',
  1,
  'Two balances should agree',
  NULL,
  NULL,
  'Two groups of GL accounts that should match (same or opposite sign), by company',
  TO_CLOB('SELECT cc.segment1 AS group_value,
       SUM(CASE WHEN INSTR('','' || :s_side_a || '','', '','' || cc.segment5 || '','') > 0 THEN b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr ELSE 0 END) AS side_a,
       SUM(CASE WHEN INSTR('','' || :s_side_b || '','', '','' || cc.segment5 || '','') > 0 THEN b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr ELSE 0 END) AS side_b,
       SUM(CASE WHEN INSTR('','' || :s_side_a || '','', '','' || cc.segment5 || '','') > 0 THEN 1 ELSE :s_sign END * (b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr)) AS exception_amount
FROM   gl_balances b
JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
AND   (INSTR('','' || :s_side_a || '','', '','' || cc.segment5 || '','') > 0 OR INSTR('','' || :s_side_b || '','', '','' || cc.segment5 || '','') > 0)
AND   (NOT EXI')
   || TO_CLOB('STS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUN')
   || TO_CLOB('T_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))
GROUP  BY cc.segment1
HAVING ABS(SUM(CASE WHEN INSTR('','' || :s_side_a || '','', '','' || cc.segment5 || '','') > 0 THEN 1 ELSE :s_sign END * (b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr))) > :p_tolerance'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_side_a, s_side_b, s_sign',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B07',
  's_side_a',
  'Side A accounts',
  'ACCOUNT_LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B07',
  's_side_b',
  'Side B accounts',
  'ACCOUNT_LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B07',
  's_sign',
  'Sign',
  'DROPDOWN',
  '1,-1',
  'Y',
  '-1',
  '1 = same sign, -1 = opposite sign',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B07',
  1,
  'Payroll clearing 50,000 Dr and payroll liability 50,000 Cr, sign -1',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B08',
  'Intercompany pairs do not net',
  'B',
  'group',
  'Company pairs whose intercompany balances do not offset (company vs intracompany segment)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B08',
  'BASE',
  1,
  'Intercompany pairs do not net',
  NULL,
  NULL,
  'Company pairs whose intercompany balances do not offset (company vs intracompany segment)',
  TO_CLOB('WITH ic AS (
  SELECT cc.segment1 AS company, cc.segment10 AS ic_company,
         SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS bal
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AND    INSTR('','' || :s_ic_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment10
)
SELECT a.company || ''-'' || a.ic_company AS group_value,
       a.bal AS side_a, NVL(p.bal,0) AS side_b,
       a.bal + NVL(p.bal,0) AS exception_amount
FROM   ic a
LEFT   JOIN ic p ON p.company = a.ic_company AND p.ic_company = a.company
WHERE  a.company < a.ic_company
AND    ABS(a.bal + NVL(p.bal,0)) > :p_tolerance'),
  'p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_ic_accounts',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B08',
  's_ic_accounts',
  'Intercompany accounts',
  'ACCOUNT_LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B08',
  1,
  '110 owes 120 25,000 and 120 is owed 25,000',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B08',
  2,
  '120 booked 24,000 only',
  'Flagged, 1,000.00', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  'Activity on an account that should be static',
  'B',
  'acct',
  'Posted activity on accounts that should not move during the period (for example retained earnings or opening balance equity), excluding allowed categories',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  'BASE',
  1,
  'Activity on an account that should be static',
  NULL,
  NULL,
  'Posted activity on accounts that should not move during the period (for example retained earnings or opening balance equity), excluding allowed categories',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, jl.code_combination_id AS ccid,
       COUNT(*) AS lines,
       SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_accounts || '','', '','' || cc.segment5 || '','') > 0
AND   (:s_allowed_categories IS NULL OR INSTR('','' || :s_allowed_categories || '','', '','' || jh.je_category || '','') = 0)
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.in')
   || TO_CLOB('clude_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit')
   || TO_CLOB('_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))
GROUP  BY cc.segment1, cc.segment5, jl.code_combination_id
HAVING ABS(SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0))) > :p_tolerance'),
  'p_check_code, p_ledger_id, p_period, p_tolerance, s_accounts, s_allowed_categories',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  's_accounts',
  'Accounts',
  'ACCOUNT_LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  's_allowed_categories',
  'Allowed categories',
  'LIST',
  NULL,
  'N',
  NULL,
  'e.g. year-end close categories',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  1,
  'Manual line on retained earnings 3100 in a normal month',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  2,
  'Year-end close category on 3100',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  'Opening balance does not match prior closing',
  'B',
  'acct',
  'Balance sheet accounts whose opening balance differs from the prior period closing balance (roll-forward break)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  'BASE',
  1,
  'Opening balance does not match prior closing',
  NULL,
  NULL,
  'Balance sheet accounts whose opening balance differs from the prior period closing balance (roll-forward break)',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, cur.code_combination_id AS ccid,
       cur.begin_balance_dr - cur.begin_balance_cr AS opening_balance,
       prv.begin_balance_dr - prv.begin_balance_cr + prv.period_net_dr - prv.period_net_cr AS prior_closing,
       (cur.begin_balance_dr - cur.begin_balance_cr) - (prv.begin_balance_dr - prv.begin_balance_cr + prv.period_net_dr - prv.period_net_cr) AS exception_amount
FROM   gl_balances cur
JOIN   gl_balances prv ON prv.code_combination_id = cur.code_combination_id
                      AND prv.ledger_id = cur.ledger_id
                      AND prv.currency_code = cur.currency_code
                      AND prv.actual_flag = ''A''
                      AND prv.period_name = :p_prior_period
JOIN   gl_code_combinations cc ON cc.code_combination_id = cur.code_combination_id
WHERE  cur.ledger_id = :p_ledger_id AND cur.period_name = :p_period
AND    cur.actual_flag = ''A'' AND cur.currency_code = :p_ledger_currency
AND    cc.account_typ')
   || TO_CLOB('e IN (''A'',''L'',''O'')
AND   (:s_exclude_accounts IS NULL OR INSTR('','' || :s_exclude_accounts || '','', '','' || cc.segment5 || '','') = 0)
AND    ABS((cur.begin_balance_dr - cur.begin_balance_cr) - (prv.begin_balance_dr - prv.begin_balance_cr + prv.period_net_dr - prv.period_net_cr)) > :p_tolerance
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.chec')
   || TO_CLOB('k_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_T')
   || TO_CLOB('YPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, p_prior_period, p_tolerance, s_exclude_accounts',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  's_exclude_accounts',
  'Accounts to skip',
  'ACCOUNT_LIST',
  NULL,
  'N',
  NULL,
  'e.g. retained earnings in the first period of the year',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  1,
  'Cash opening 100,000 equals prior closing 100,000',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  2,
  'Opening 100,000 vs prior closing 98,500 (late post into a closed period)',
  'Flagged, 1,500.00', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B11',
  'Two ledgers should agree',
  'B',
  'group',
  'Accounts whose balance or activity differs between the primary ledger and a secondary or reporting ledger in the same currency',
  'BASE',
  'Assumes both ledgers share the chart of accounts and currency. For a different currency, compare in the reporting currency.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B11',
  'BASE',
  1,
  'Two ledgers should agree',
  NULL,
  NULL,
  'Accounts whose balance or activity differs between the primary ledger and a secondary or reporting ledger in the same currency',
  TO_CLOB('WITH p AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account,
         SUM(DECODE(:s_measure, ''ACTIVITY'', b.period_net_dr - b.period_net_cr, b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr)) AS amt
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE ')
   || TO_CLOB('sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_')
   || TO_CLOB('from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))
  GROUP  BY cc.segment1, cc.segment5
), s AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account,
         SUM(DECODE(:s_measure, ''ACTIVITY'', b.period_net_dr - b.period_net_cr, b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr)) AS amt
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :s_target_ledger_id AND b.period_name = :p_period
  AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  GROUP  BY cc.segment1, cc.segment5
)
SELECT NVL(p.company, s.company) || ''-'' || NVL(p.account, s.account) AS group_value,
       NVL(p.amt,0) AS side_a, NVL(s.amt,0) AS side_b,
       NVL(p.amt,0) - NVL(s.amt,0) AS exception_amount
FROM   p FULL OUTER J')
   || TO_CLOB('OIN s ON s.company = p.company AND s.account = p.account
WHERE  ABS(NVL(p.amt,0) - NVL(s.amt,0)) > :p_tolerance'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_measure, s_target_ledger_id',
  2000,
  60,
  'IN_TEST',
  'N',
  'Assumes both ledgers share the chart of accounts and currency. For a different currency, compare in the reporting currency.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B11',
  's_target_ledger_id',
  'Other ledger',
  'LEDGER',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B11',
  's_measure',
  'Measure',
  'DROPDOWN',
  'BALANCE,ACTIVITY',
  'Y',
  'BALANCE',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B11',
  1,
  'Same balance in primary and secondary ledger',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B11',
  2,
  'Adjustment posted only in primary',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  'Segment value rule',
  'C',
  'line',
  'Lines on an account range where another segment must (or must not) hold set values. The Check Runner runs the query once per rule row in the check settings.',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  'BASE',
  1,
  'Segment value rule',
  NULL,
  NULL,
  'Lines on an account range where another segment must (or must not) hold set values. The Check Runner runs the query once per rule row in the check settings.',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jl.code_combination_id AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       cc.segment1 AS company, cc.segment5 AS account,
       CASE :s_segment WHEN ''COMPANY'' THEN cc.segment1 WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         WHEN ''LOCATION'' THEN cc.segment3 WHEN ''DEPARTMENT'' THEN cc.segment4
                         WHEN ''ACCOUNT'' THEN cc.segment5 WHEN ''CHANNEL'' THEN cc.segment6
                         WHEN ''PRODUCT'' THEN cc.segment7 WHEN ''AFFILIATE'' THEN cc.segment8
                         WHEN ''PROJECT'' THEN cc.segment9 WHEN ''INTRACOMPANY'' THEN cc.segment10 END AS tested_value,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actua')
   || TO_CLOB('l_flag = ''A''
AND    cc.segment5 BETWEEN :s_acct_from AND :s_acct_to
AND  ((:s_rule = ''MUST''     AND INSTR('','' || :s_values || '','', '','' || CASE :s_segment WHEN ''COMPANY'' THEN cc.segment1 WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         WHEN ''LOCATION'' THEN cc.segment3 WHEN ''DEPARTMENT'' THEN cc.segment4
                         WHEN ''ACCOUNT'' THEN cc.segment5 WHEN ''CHANNEL'' THEN cc.segment6
                         WHEN ''PRODUCT'' THEN cc.segment7 WHEN ''AFFILIATE'' THEN cc.segment8
                         WHEN ''PROJECT'' THEN cc.segment9 WHEN ''INTRACOMPANY'' THEN cc.segment10 END || '','') = 0)
  OR  (:s_rule = ''MUST_NOT'' AND INSTR('','' || :s_values || '','', '','' || CASE :s_segment WHEN ''COMPANY'' THEN cc.segment1 WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         WHEN ''LOCATION'' THEN cc.segment3 WHEN ''DEPARTMENT'' THEN cc.segment4
                         WHEN ''ACCOUNT'' THEN cc.segment5 WHEN ''CHANNEL'' THEN cc.segment6
                         WHEN ''PRODUCT'' THEN cc.segme')
   || TO_CLOB('nt7 WHEN ''AFFILIATE'' THEN cc.segment8
                         WHEN ''PROJECT'' THEN cc.segment9 WHEN ''INTRACOMPANY'' THEN cc.segment10 END || '','') > 0))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND')
   || TO_CLOB(' sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period, s_acct_from, s_acct_to, s_rule, s_segment, s_values',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  's_acct_from',
  'Account from',
  'ACCOUNT',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  's_acct_to',
  'Account to',
  'ACCOUNT',
  NULL,
  'Y',
  NULL,
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  's_segment',
  'Segment to test',
  'DROPDOWN',
  'COMPANY,BUSINESS_UNIT,LOCATION,DEPARTMENT,ACCOUNT,CHANNEL,PRODUCT,AFFILIATE,PROJECT,INTRACOMPANY',
  'Y',
  NULL,
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  's_rule',
  'Rule',
  'DROPDOWN',
  'MUST,MUST_NOT',
  'Y',
  'MUST',
  'MUST: any other value is an exception',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  's_values',
  'Values',
  'LIST',
  NULL,
  'Y',
  NULL,
  'Comma-separated, e.g. 00000',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  1,
  'Line on 4010 with location 00000, rule LOCATION MUST 00000',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  2,
  'Line on 4010 with location 30210, rule LOCATION MUST 00000',
  'Flagged, 1 line', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  3,
  'Line on 6100 with location 30210 (outside 4000 to 4999)',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  4,
  'Line on 4010 in another ledger',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  'Source or category hits the wrong accounts',
  'C',
  'line',
  'Lines of a source or category posted outside the allowed account range',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  'BASE',
  1,
  'Source or category hits the wrong accounts',
  NULL,
  NULL,
  'Lines of a source or category posted outside the allowed account range',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jl.code_combination_id AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       cc.segment1 AS company, cc.segment5 AS account,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND  ((:s_match_on = ''SOURCE''   AND INSTR('','' || :s_values || '','', '','' || jh.je_source || '','') > 0)
  OR  (:s_match_on = ''CATEGORY'' AND INSTR('','' || :s_values || '','', '','' || jh.je_category || '','') > 0))
AND    cc.segment5 NOT BETWEEN :s_allowed_from AND :s_allowed_to
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SEL')
   || TO_CLOB('ECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYP')
   || TO_CLOB('E'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period, s_allowed_from, s_allowed_to, s_match_on, s_values',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  's_match_on',
  'Match on',
  'DROPDOWN',
  'SOURCE,CATEGORY',
  'Y',
  'CATEGORY',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  's_values',
  'Sources or categories',
  'LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  's_allowed_from',
  'Allowed account from',
  'ACCOUNT',
  NULL,
  'Y',
  NULL,
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  's_allowed_to',
  'Allowed account to',
  'ACCOUNT',
  NULL,
  'Y',
  NULL,
  NULL,
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  1,
  'COGS recognition line on 4100',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  2,
  'COGS recognition line on 6100',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C03',
  'Disabled or end-dated account used',
  'C',
  'line',
  'Postings to disabled or end-dated account combinations',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C03',
  'BASE',
  1,
  'Disabled or end-dated account used',
  NULL,
  NULL,
  'Postings to disabled or end-dated account combinations',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jl.code_combination_id AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       cc.segment1 AS company, cc.segment5 AS account,
       cc.enabled_flag, cc.end_date_active,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND   (cc.enabled_flag = ''N'' OR cc.end_date_active < jl.effective_date)
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''')
   || TO_CLOB('Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope s')
   || TO_CLOB('x
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C03',
  1,
  'Line on a combination end-dated last month',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C03',
  2,
  'Line on an enabled combination',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  'New account combination used',
  'C',
  'acct',
  'Account combinations created during the period and posted to (catches combinations created by mistake through dynamic insertion or uploads)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  'BASE',
  1,
  'New account combination used',
  NULL,
  NULL,
  'Account combinations created during the period and posted to (catches combinations created by mistake through dynamic insertion or uploads)',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, cc.code_combination_id AS ccid,
       cc.creation_date AS combination_created, cc.created_by,
       COUNT(*) AS lines,
       SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) AS exception_amount
FROM   gl_code_combinations cc
JOIN   gl_je_lines jl   ON jl.code_combination_id = cc.code_combination_id
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    cc.creation_date >= :p_period_start
AND    cc.creation_date <  :p_period_end + 1
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  A')
   || TO_CLOB('ND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   W')
   || TO_CLOB('HERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))
GROUP  BY cc.segment1, cc.segment5, cc.code_combination_id, cc.creation_date, cc.created_by
HAVING ABS(SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0))) >= NVL(:s_min_amount, 0)'),
  'p_check_code, p_ledger_id, p_period, p_period_end, p_period_start, s_min_amount',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'N',
  '0',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  1,
  'Combination created 12-OCT and used in OCT-26',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  2,
  'Combination created last year',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  'Missing or generic description',
  'C',
  'line',
  'Manual journal lines with no description, a very short one, or a generic word such as ADJ or MISC',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  'BASE',
  1,
  'Missing or generic description',
  NULL,
  NULL,
  'Manual journal lines with no description, a very short one, or a generic word such as ADJ or MISC',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jl.code_combination_id AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       cc.segment1 AS company, cc.segment5 AS account,
       NVL(jl.description, jh.description) AS description,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_sources || '','', '','' || jh.je_source || '','') > 0
AND    ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) >= :s_min_amount
AND   (TRIM(NVL(jl.description, jh.description)) IS NULL
   OR  LENGTH(TRIM(NVL(jl.description, jh.description))) < :s_min_length
   OR  INSTR('','' || :s_generic_words || '','', '','' || UPPER(TRIM(NVL(jl.description, jh.description))) || '','') > 0)
AND   (NOT EXISTS ')
   || TO_CLOB('(SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TY')
   || TO_CLOB('PE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period, s_generic_words, s_min_amount, s_min_length, s_sources',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  's_sources',
  'Sources',
  'LIST',
  NULL,
  'Y',
  'Manual,Spreadsheet',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  's_generic_words',
  'Generic words',
  'LIST',
  NULL,
  'Y',
  'ADJ,ADJUSTMENT,MISC,TEST,JOURNAL,CORRECTION,ENTRY',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  's_min_length',
  'Minimum length',
  'NUMBER',
  NULL,
  'Y',
  '10',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '1000',
  NULL,
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  1,
  'Manual line 25,000 with description ''ADJ''',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  2,
  'Manual line with ''Reclass freight Oct to 6120 per J.Smith''',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  'Segment pair rule',
  'C',
  'line',
  'Lines where one segment holds certain values and a second segment must (or must not) hold set values (cross-validation style rule)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  'BASE',
  1,
  'Segment pair rule',
  NULL,
  NULL,
  'Lines where one segment holds certain values and a second segment must (or must not) hold set values (cross-validation style rule)',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jl.code_combination_id AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       cc.segment1 AS company, cc.segment5 AS account,
       CASE :s_if_segment WHEN ''COMPANY'' THEN cc.segment1 WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         WHEN ''LOCATION'' THEN cc.segment3 WHEN ''DEPARTMENT'' THEN cc.segment4
                         WHEN ''ACCOUNT'' THEN cc.segment5 WHEN ''CHANNEL'' THEN cc.segment6
                         WHEN ''PRODUCT'' THEN cc.segment7 WHEN ''AFFILIATE'' THEN cc.segment8
                         WHEN ''PROJECT'' THEN cc.segment9 WHEN ''INTRACOMPANY'' THEN cc.segment10 END AS if_value,
       CASE :s_then_segment WHEN ''COMPANY'' THEN cc.segment1 WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         WHEN ''LOCATION'' THEN cc.segment3 WHEN ''DEPARTMENT'' THEN cc.segment4
                         WHEN ''ACCOUNT'' THEN cc.segment5 WHEN ''CHANNEL'' THEN cc.segment6
                         WHEN ''PRODUCT'' THEN cc.segment7 WHEN ')
   || TO_CLOB('''AFFILIATE'' THEN cc.segment8
                         WHEN ''PROJECT'' THEN cc.segment9 WHEN ''INTRACOMPANY'' THEN cc.segment10 END AS then_value,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_if_values || '','', '','' || CASE :s_if_segment WHEN ''COMPANY'' THEN cc.segment1 WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         WHEN ''LOCATION'' THEN cc.segment3 WHEN ''DEPARTMENT'' THEN cc.segment4
                         WHEN ''ACCOUNT'' THEN cc.segment5 WHEN ''CHANNEL'' THEN cc.segment6
                         WHEN ''PRODUCT'' THEN cc.segment7 WHEN ''AFFILIATE'' THEN cc.segment8
                         WHEN ''PROJECT'' THEN cc.segment9 WHEN ''INTRACOMPANY'' THEN cc.segment1')
   || TO_CLOB('0 END || '','') > 0
AND  ((:s_rule = ''MUST''     AND INSTR('','' || :s_then_values || '','', '','' || CASE :s_then_segment WHEN ''COMPANY'' THEN cc.segment1 WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         WHEN ''LOCATION'' THEN cc.segment3 WHEN ''DEPARTMENT'' THEN cc.segment4
                         WHEN ''ACCOUNT'' THEN cc.segment5 WHEN ''CHANNEL'' THEN cc.segment6
                         WHEN ''PRODUCT'' THEN cc.segment7 WHEN ''AFFILIATE'' THEN cc.segment8
                         WHEN ''PROJECT'' THEN cc.segment9 WHEN ''INTRACOMPANY'' THEN cc.segment10 END || '','') = 0)
  OR  (:s_rule = ''MUST_NOT'' AND INSTR('','' || :s_then_values || '','', '','' || CASE :s_then_segment WHEN ''COMPANY'' THEN cc.segment1 WHEN ''BUSINESS_UNIT'' THEN cc.segment2
                         WHEN ''LOCATION'' THEN cc.segment3 WHEN ''DEPARTMENT'' THEN cc.segment4
                         WHEN ''ACCOUNT'' THEN cc.segment5 WHEN ''CHANNEL'' THEN cc.segment6
                         WHEN ''PRODUCT'' THEN cc.segment7 WHEN ''AFFILIATE'' THEN cc.s')
   || TO_CLOB('egment8
                         WHEN ''PROJECT'' THEN cc.segment9 WHEN ''INTRACOMPANY'' THEN cc.segment10 END || '','') > 0))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXIS')
   || TO_CLOB('TS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period, s_if_segment, s_if_values, s_rule, s_then_segment, s_then_values',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  's_if_segment',
  'If segment',
  'DROPDOWN',
  'COMPANY,BUSINESS_UNIT,LOCATION,DEPARTMENT,ACCOUNT,CHANNEL,PRODUCT,AFFILIATE,PROJECT,INTRACOMPANY',
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  's_if_values',
  'If values',
  'LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  's_then_segment',
  'Then segment',
  'DROPDOWN',
  'COMPANY,BUSINESS_UNIT,LOCATION,DEPARTMENT,ACCOUNT,CHANNEL,PRODUCT,AFFILIATE,PROJECT,INTRACOMPANY',
  'Y',
  NULL,
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  's_rule',
  'Rule',
  'DROPDOWN',
  'MUST,MUST_NOT',
  'Y',
  'MUST_NOT',
  NULL,
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  's_then_values',
  'Then values',
  'LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  1,
  'Company 110 with department 900 where 900 is not allowed for 110',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  2,
  'Company 120 with department 900',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  'Manual journals on controlled accounts',
  'J',
  'acct',
  'Posted lines from manual sources on accounts that should only be fed by a subledger',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  'BASE',
  1,
  'Manual journals on controlled accounts',
  NULL,
  NULL,
  'Posted lines from manual sources on accounts that should only be fed by a subledger',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, jl.code_combination_id AS ccid,
       COUNT(*) AS manual_lines,
       SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_manual_sources || '','', '','' || jh.je_source || '','') > 0
AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
        ')
   || TO_CLOB('          AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
         ')
   || TO_CLOB('          WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))
GROUP  BY cc.segment1, cc.segment5, jl.code_combination_id'),
  'p_check_code, p_ledger_id, p_period, s_control_accounts, s_manual_sources',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  's_manual_sources',
  'Manual sources',
  'LIST',
  NULL,
  'Y',
  'Manual,Spreadsheet,ADI',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  's_control_accounts',
  'Control accounts',
  'ACCOUNT_LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  1,
  'Manual line on control account 1510',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  2,
  'Assets line on 1510',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  3,
  'Manual line on 6100 (not a control account)',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  'Large journal lines',
  'J',
  'line',
  'Posted lines above an amount',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  'BASE',
  1,
  'Large journal lines',
  NULL,
  NULL,
  'Posted lines above an amount',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jl.code_combination_id AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       cc.segment1 AS company, cc.segment5 AS account,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND  ((:s_side IN (''EITHER'',''DR'') AND NVL(jl.accounted_dr,0) > :s_limit)
  OR  (:s_side IN (''EITHER'',''CR'') AND NVL(jl.accounted_cr,0) > :s_limit))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''C')
   || TO_CLOB('OMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM ')
   || TO_CLOB('rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period, s_limit, s_side',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  's_limit',
  'Limit',
  'AMOUNT',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  's_side',
  'Side',
  'DROPDOWN',
  'EITHER,DR,CR',
  'Y',
  'EITHER',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  1,
  'Line of 260,000.00 with limit 250,000.00',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  2,
  'Line of 250,000.00 exactly',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  3,
  'Unposted journal of 900,000.00',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J03',
  'Approval rule not followed',
  'J',
  'line',
  'Journals from set sources over an amount that carry no approval in the agreed approval field',
  'BASE',
  'Approval is read from GL_JE_HEADERS.ATTRIBUTE1. Confirm the approval field with Ricoh (descriptive flexfield or GL journal approval on GL_JE_BATCHES.APPROVAL_STATUS_CODE).',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J03',
  'BASE',
  1,
  'Approval rule not followed',
  NULL,
  NULL,
  'Journals from set sources over an amount that carry no approval in the agreed approval field',
  TO_CLOB('SELECT jh.je_header_id, CAST(NULL AS NUMBER) AS je_line_num, CAST(NULL AS NUMBER) AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       jh.attribute1 AS approval_status,
       jh.running_total_accounted_dr AS exception_amount
FROM   gl_je_headers jh
WHERE  jh.ledger_id = :p_ledger_id AND jh.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_sources || '','', '','' || jh.je_source || '','') > 0
AND    jh.running_total_accounted_dr > :s_min_amount
AND    NVL(jh.attribute1, ''X'') <> :s_approved_value'),
  'p_ledger_id, p_period, s_approved_value, s_min_amount, s_sources',
  2000,
  60,
  'IN_TEST',
  'N',
  'Approval is read from GL_JE_HEADERS.ATTRIBUTE1. Confirm the approval field with Ricoh (descriptive flexfield or GL journal approval on GL_JE_BATCHES.APPROVAL_STATUS_CODE).', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J03',
  's_sources',
  'Sources',
  'LIST',
  NULL,
  'Y',
  'Manual,Spreadsheet',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J03',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '50000',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J03',
  's_approved_value',
  'Approved value',
  'TEXT',
  NULL,
  'Y',
  'Approved',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J03',
  1,
  'Manual journal 60,000 with approval ''Approved''',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J03',
  2,
  'Manual journal 60,000 with blank approval',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J04',
  'Posted after close or back-dated',
  'J',
  'line',
  'Journals posted more than the allowed days after the period end date',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J04',
  'BASE',
  1,
  'Posted after close or back-dated',
  NULL,
  NULL,
  'Journals posted more than the allowed days after the period end date',
  TO_CLOB('SELECT jh.je_header_id, CAST(NULL AS NUMBER) AS je_line_num, CAST(NULL AS NUMBER) AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       jh.posted_date, ps.end_date AS period_end,
       jh.running_total_accounted_dr AS exception_amount
FROM   gl_je_headers jh
JOIN   gl_period_statuses ps ON ps.ledger_id = jh.ledger_id
                            AND ps.period_name = jh.period_name
                            AND ps.application_id = 101
WHERE  jh.ledger_id = :p_ledger_id AND jh.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    jh.posted_date > ps.end_date + :s_days_allowed'),
  'p_ledger_id, p_period, s_days_allowed',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J04',
  's_days_allowed',
  'Days allowed after period end',
  'NUMBER',
  NULL,
  'Y',
  '3',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J04',
  1,
  'Posted 2 days after period end, 3 allowed',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J04',
  2,
  'Posted 9 days after period end',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  'Unusual preparer for the account',
  'J',
  'line',
  'Lines prepared by a user who rarely posts to that account',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  'BASE',
  1,
  'Unusual preparer for the account',
  NULL,
  NULL,
  'Lines prepared by a user who rarely posts to that account',
  TO_CLOB('WITH seen AS (
  SELECT jl.code_combination_id AS ccid, jh.created_by,
         COUNT(DISTINCT jh.period_name) AS periods_seen
  FROM   gl_je_lines jl
  JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
  WHERE  jl.ledger_id = :p_ledger_id AND jh.status = ''P'' AND jh.actual_flag = ''A''
  AND    jl.effective_date >= ADD_MONTHS(:p_period_start, -:s_lookback)
  AND    jl.effective_date <  :p_period_start
  GROUP  BY jl.code_combination_id, jh.created_by
)
SELECT jl.je_header_id, jl.je_line_num, jl.code_combination_id AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       jh.created_by, cc.segment1 AS company, cc.segment5 AS account,
       NVL(s.periods_seen, 0) AS periods_seen,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
LEFT   JOIN seen s ON s.ccid = jl.code_combination_id A')
   || TO_CLOB('ND s.created_by = jh.created_by
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    NVL(s.periods_seen, 0) < :s_min_periods
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  A')
   || TO_CLOB('ND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period, p_period_start, s_lookback, s_min_periods',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  's_lookback',
  'Look-back months',
  'NUMBER',
  NULL,
  'Y',
  '12',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  's_min_periods',
  'Minimum periods seen',
  'NUMBER',
  NULL,
  'Y',
  '2',
  'Fewer than this is unusual',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  1,
  'Preparer posted here in 8 of the last 12 periods',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  2,
  'Preparer never posted here before',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J06',
  'Same person prepared and approved',
  'J',
  'line',
  'Journals where the preparer is also the approver (segregation of duties)',
  'BASE',
  'Uses GL journal approval (GL_JE_BATCHES.APPROVER_EMPLOYEE_ID). If Ricoh records approval elsewhere, change the approver column.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J06',
  'BASE',
  1,
  'Same person prepared and approved',
  NULL,
  NULL,
  'Journals where the preparer is also the approver (segregation of duties)',
  TO_CLOB('SELECT jh.je_header_id, CAST(NULL AS NUMBER) AS je_line_num, CAST(NULL AS NUMBER) AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       fu.user_name AS preparer,
       jh.running_total_accounted_dr AS exception_amount
FROM   gl_je_headers jh
JOIN   gl_je_batches jb ON jb.je_batch_id = jh.je_batch_id
JOIN   fnd_user fu      ON fu.user_id = jh.created_by
WHERE  jh.ledger_id = :p_ledger_id AND jh.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    jb.approver_employee_id = fu.employee_id'),
  'p_ledger_id, p_period',
  2000,
  60,
  'IN_TEST',
  'N',
  'Uses GL journal approval (GL_JE_BATCHES.APPROVER_EMPLOYEE_ID). If Ricoh records approval elsewhere, change the approver column.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J06',
  1,
  'Prepared by A. Shah, approved by L. Park',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J06',
  2,
  'Prepared and approved by A. Shah',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  'Possible duplicate journals',
  'J',
  'line',
  'Lines with the same account and amount within N days of another posted line',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  'BASE',
  1,
  'Possible duplicate journals',
  NULL,
  NULL,
  'Lines with the same account and amount within N days of another posted line',
  TO_CLOB('SELECT a.je_header_id, a.je_line_num, a.code_combination_id AS ccid, ha.name AS journal, ha.je_source, ha.je_category,
       b.je_header_id AS possible_duplicate_of,
       cc.segment1 AS company, cc.segment5 AS account,
       NVL(a.accounted_dr,0) - NVL(a.accounted_cr,0) AS exception_amount
FROM   gl_je_lines a
JOIN   gl_je_headers ha ON ha.je_header_id = a.je_header_id
JOIN   gl_je_lines b    ON b.code_combination_id = a.code_combination_id
                       AND b.ledger_id = a.ledger_id
                       AND NVL(b.accounted_dr,0) - NVL(b.accounted_cr,0) = NVL(a.accounted_dr,0) - NVL(a.accounted_cr,0)
                       AND b.je_header_id < a.je_header_id
                       AND ABS(b.effective_date - a.effective_date) <= :s_days
JOIN   gl_je_headers hb ON hb.je_header_id = b.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = a.code_combination_id
WHERE  a.ledger_id = :p_ledger_id AND a.period_name = :p_period
AND    ha.status = ''P'' AND ha.actu')
   || TO_CLOB('al_flag = ''A''
AND    hb.status = ''P'' AND hb.actual_flag = ''A''
AND    NVL(hb.reversed_je_header_id, -1) <> ha.je_header_id
AND    NVL(ha.reversed_je_header_id, -1) <> hb.je_header_id
AND    ABS(NVL(a.accounted_dr,0) - NVL(a.accounted_cr,0)) >= :s_min_amount
AND   (:s_match_description = ''N'' OR NVL(a.description,''-'') = NVL(b.description,''-''))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_')
   || TO_CLOB('audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)')
   || TO_CLOB('
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period, s_days, s_match_description, s_min_amount',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  's_days',
  'Within days',
  'NUMBER',
  NULL,
  'Y',
  '5',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  's_match_description',
  'Also match description',
  'DROPDOWN',
  'Y,N',
  'Y',
  'N',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '1000',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  1,
  'Two lines 18,400.00 on 2000 two days apart',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  2,
  'A journal and its reversal',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J08',
  'Accrual not reversed',
  'J',
  'line',
  'Prior-period accruals marked to reverse that have not been reversed',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J08',
  'BASE',
  1,
  'Accrual not reversed',
  NULL,
  NULL,
  'Prior-period accruals marked to reverse that have not been reversed',
  TO_CLOB('SELECT jh.je_header_id, CAST(NULL AS NUMBER) AS je_line_num, CAST(NULL AS NUMBER) AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       jh.accrual_rev_period_name, jh.accrual_rev_status,
       jh.running_total_accounted_dr AS exception_amount
FROM   gl_je_headers jh
WHERE  jh.ledger_id = :p_ledger_id
AND    jh.period_name = :p_prior_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_categories || '','', '','' || jh.je_category || '','') > 0
AND    jh.accrual_rev_flag = ''Y''
AND    NVL(jh.accrual_rev_status, ''X'') <> ''R'''),
  'p_ledger_id, p_prior_period, s_categories',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J08',
  's_categories',
  'Accrual categories',
  'LIST',
  NULL,
  'Y',
  'Accrual',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J08',
  1,
  'SEP-26 accrual flagged to reverse, reversed in OCT-26',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J08',
  2,
  'SEP-26 accrual flagged to reverse, not reversed',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  'Round amounts',
  'J',
  'line',
  'Manual lines with round amounts above a minimum',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  'BASE',
  1,
  'Round amounts',
  NULL,
  NULL,
  'Manual lines with round amounts above a minimum',
  TO_CLOB('SELECT jl.je_header_id, jl.je_line_num, jl.code_combination_id AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       cc.segment1 AS company, cc.segment5 AS account,
       NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0) AS exception_amount
FROM   gl_je_lines jl
JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_manual_sources || '','', '','' || jh.je_source || '','') > 0
AND    ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) >= :s_min_amount
AND    MOD(ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)), :s_round_to) = 0
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_c')
   || TO_CLOB('heck_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
  ')
   || TO_CLOB('                AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_id, p_period, s_manual_sources, s_min_amount, s_round_to',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  's_manual_sources',
  'Manual sources',
  'LIST',
  NULL,
  'Y',
  'Manual,Spreadsheet,ADI',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  's_round_to',
  'Round to',
  'AMOUNT',
  NULL,
  'Y',
  '1000',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '10000',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  1,
  'Manual line 50,000.00',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  2,
  'Manual line 50,012.37',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  'Posted at weekends or outside working hours',
  'J',
  'line',
  'Journals created or posted at a weekend or outside set working hours',
  'BASE',
  'Dates are in the database time zone; confirm it matches the users'' working time zone.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  'BASE',
  1,
  'Posted at weekends or outside working hours',
  NULL,
  NULL,
  'Journals created or posted at a weekend or outside set working hours',
  TO_CLOB('SELECT jh.je_header_id, CAST(NULL AS NUMBER) AS je_line_num, CAST(NULL AS NUMBER) AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       DECODE(:s_date_basis, ''POSTED'', jh.posted_date, jh.creation_date) AS tested_date,
       jh.running_total_accounted_dr AS exception_amount
FROM   gl_je_headers jh
WHERE  jh.ledger_id = :p_ledger_id AND jh.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_sources || '','', '','' || jh.je_source || '','') > 0
AND    jh.running_total_accounted_dr >= :s_min_amount
AND   (TO_CHAR(DECODE(:s_date_basis, ''POSTED'', jh.posted_date, jh.creation_date), ''DY'', ''NLS_DATE_LANGUAGE=ENGLISH'') IN (''SAT'',''SUN'')
   OR  TO_NUMBER(TO_CHAR(DECODE(:s_date_basis, ''POSTED'', jh.posted_date, jh.creation_date), ''HH24'')) < :s_start_hour
   OR  TO_NUMBER(TO_CHAR(DECODE(:s_date_basis, ''POSTED'', jh.posted_date, jh.creation_date), ''HH24'')) >= :s_end_hour)'),
  'p_ledger_id, p_period, s_date_basis, s_end_hour, s_min_amount, s_sources, s_start_hour',
  2000,
  60,
  'IN_TEST',
  'N',
  'Dates are in the database time zone; confirm it matches the users'' working time zone.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  's_date_basis',
  'Date to test',
  'DROPDOWN',
  'CREATED,POSTED',
  'Y',
  'CREATED',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  's_start_hour',
  'Working day starts (hour)',
  'NUMBER',
  NULL,
  'Y',
  '7',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  's_end_hour',
  'Working day ends (hour)',
  'NUMBER',
  NULL,
  'Y',
  '20',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  's_sources',
  'Sources',
  'LIST',
  NULL,
  'Y',
  'Manual,Spreadsheet',
  NULL,
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '10000',
  NULL,
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  1,
  'Manual journal created Saturday 23:10',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  2,
  'Manual journal created Tuesday 10:30',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  'Expected journal missing',
  'J',
  'close',
  'An entry that should happen every period (revaluation, allocation, depreciation, payroll, rent accrual) was not posted. One row per check setting.',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  'BASE',
  1,
  'Expected journal missing',
  NULL,
  NULL,
  'An entry that should happen every period (revaluation, allocation, depreciation, payroll, rent accrual) was not posted. One row per check setting.',
  TO_CLOB('SELECT :s_expected_name AS item_ref,
       CAST(NULL AS NUMBER) AS item_id,
       ''MISSING'' AS status,
       COUNT(jh.je_header_id) AS journals_found,
       0 AS exception_amount
FROM   gl_je_headers jh
WHERE  jh.ledger_id = :p_ledger_id AND jh.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND   (:s_source IS NULL OR jh.je_source = :s_source)
AND   (:s_category IS NULL OR jh.je_category = :s_category)
AND   (:s_accounts IS NULL OR EXISTS (
         SELECT 1 FROM gl_je_lines jl
         JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
         WHERE  jl.je_header_id = jh.je_header_id
         AND    INSTR('','' || :s_accounts || '','', '','' || cc.segment5 || '','') > 0))
HAVING COUNT(jh.je_header_id) < :s_min_count'),
  'p_ledger_id, p_period, s_accounts, s_category, s_expected_name, s_min_count, s_source',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  's_expected_name',
  'Expected entry name',
  'TEXT',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  's_source',
  'Source',
  'TEXT',
  NULL,
  'N',
  NULL,
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  's_category',
  'Category',
  'TEXT',
  NULL,
  'N',
  NULL,
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  's_accounts',
  'Accounts it should hit',
  'ACCOUNT_LIST',
  NULL,
  'N',
  NULL,
  NULL,
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  's_min_count',
  'Minimum journals',
  'NUMBER',
  NULL,
  'Y',
  '1',
  NULL,
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  1,
  'Revaluation journal posted in OCT-26',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  2,
  'No revaluation journal in OCT-26',
  'Flagged, 1 item', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J12',
  'Amounts just under an approval limit',
  'J',
  'line',
  'Journals whose total sits just below an approval limit (possible splitting to avoid approval)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J12',
  'BASE',
  1,
  'Amounts just under an approval limit',
  NULL,
  NULL,
  'Journals whose total sits just below an approval limit (possible splitting to avoid approval)',
  TO_CLOB('SELECT jh.je_header_id, CAST(NULL AS NUMBER) AS je_line_num, CAST(NULL AS NUMBER) AS ccid, jh.name AS journal, jh.je_source, jh.je_category,
       jh.running_total_accounted_dr AS exception_amount
FROM   gl_je_headers jh
WHERE  jh.ledger_id = :p_ledger_id AND jh.period_name = :p_period
AND    jh.status = ''P'' AND jh.actual_flag = ''A''
AND    INSTR('','' || :s_sources || '','', '','' || jh.je_source || '','') > 0
AND    jh.running_total_accounted_dr >= :s_limit * (1 - :s_band_pct / 100)
AND    jh.running_total_accounted_dr <  :s_limit'),
  'p_ledger_id, p_period, s_band_pct, s_limit, s_sources',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J12',
  's_limit',
  'Approval limit',
  'AMOUNT',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J12',
  's_band_pct',
  'Band below the limit (%)',
  'NUMBER',
  NULL,
  'Y',
  '5',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J12',
  's_sources',
  'Sources',
  'LIST',
  NULL,
  'Y',
  'Manual,Spreadsheet',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J12',
  1,
  'Journal 49,800 with limit 50,000 and band 5%',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J12',
  2,
  'Journal 40,000',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'Subledger balance vs GL control',
  'S',
  'sldiff',
  'Difference between a subledger total and its GL control accounts. One stored, tested query version per subledger and measure, plus an Any subledger version for modules added later.',
  'ANY',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'ANY',
  1,
  'Any subledger: accounting vs GL',
  'Any module on Subledger Accounting',
  'Accounting this period',
  'Final subledger accounting this period by company and account against posted GL activity on the same control accounts. Works for every module that posts through Subledger Accounting (Payables, Receivables, Assets, Cost Management, Projects, Lease, Cash Management, and modules added later). Setting s_application_id picks the module.',
  TO_CLOB('WITH sl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account,
         SUM(NVL(l.accounted_dr,0) - NVL(l.accounted_cr,0)) AS total
  FROM   xla_ae_headers h
  JOIN   xla_ae_lines l ON l.ae_header_id = h.ae_header_id
                       AND l.application_id = h.application_id
  JOIN   gl_code_combinations cc ON cc.code_combination_id = l.code_combination_id
  WHERE  h.ledger_id = :p_ledger_id AND h.period_name = :p_period
  AND    h.application_id = :s_application_id
  AND    h.accounting_entry_status_code = ''F''
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
), gl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account,
         SUM(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) AS total
  FROM   gl_je_lines jl
  JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
  JOIN   gl_code_combinations cc ON cc.code_combination_id = jl.code_combination_id
  WHERE  jl.ledger_id = :p_ledger_id AND jl.')
   || TO_CLOB('period_name = :p_period  AND    jh.status = ''P'' AND jh.actual_flag = ''A''
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
)
SELECT gl.company, gl.account, NVL(sl.total,0) AS subledger_total, gl.total AS gl_total,
       gl.total - NVL(sl.total,0) AS exception_amount
FROM   gl LEFT JOIN sl ON sl.company = gl.company AND sl.account = gl.account
WHERE  ABS(gl.total - NVL(sl.total,0)) > :p_tolerance'),
  'p_ledger_id, p_period, p_tolerance, s_application_id, s_control_accounts',
  2000,
  60,
  'IN_TEST',
  'N',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_COST',
  1,
  'Fixed Assets: asset cost',
  'Fixed Assets',
  'Asset cost',
  'Asset cost in the FA book as it stood at the period close date, by cost account, against the GL cost accounts. FA keeps only the natural account for cost, so this version compares by account across companies.',
  TO_CLOB('WITH sl AS (
  SELECT cb.asset_cost_acct AS account, SUM(bk.cost) AS total
  FROM   fa_books bk
  JOIN   fa_additions_b ad    ON ad.asset_id = bk.asset_id
  JOIN   fa_category_books cb ON cb.category_id = ad.asset_category_id
                             AND cb.book_type_code = bk.book_type_code
  JOIN   fa_deprn_periods dp  ON dp.book_type_code = bk.book_type_code
                             AND dp.period_name = :p_period
  WHERE  bk.book_type_code = :s_book
  AND    bk.date_effective <= NVL(dp.period_close_date, SYSDATE)
  AND    NVL(bk.date_ineffective, SYSDATE + 1) > NVL(dp.period_close_date, SYSDATE)
  GROUP  BY cb.asset_cost_acct
), gl AS (
  SELECT cc.segment5 AS account, SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS total
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period  AND    b.actual_flag = ''A'' AND b.currency_code =')
   || TO_CLOB(' :p_ledger_currency
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment5
)
SELECT CAST(NULL AS VARCHAR2(30)) AS company, gl.account, NVL(sl.total,0) AS subledger_total, gl.total AS gl_total,
       gl.total - NVL(sl.total,0) AS exception_amount
FROM   gl LEFT JOIN sl ON sl.account = gl.account
WHERE  ABS(gl.total - NVL(sl.total,0)) > :p_tolerance'),
  'p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_book, s_control_accounts',
  2000,
  60,
  'IN_TEST',
  'N',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_DEPRN',
  1,
  'Fixed Assets: depreciation expense',
  'Fixed Assets',
  'Depreciation expense',
  'This period''s depreciation by expense account and company (from each asset''s distribution) against GL activity on the expense accounts.',
  TO_CLOB('WITH sl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account, SUM(dd.deprn_amount) AS total
  FROM   fa_deprn_detail dd
  JOIN   fa_distribution_history dh ON dh.distribution_id = dd.distribution_id
  JOIN   gl_code_combinations cc    ON cc.code_combination_id = dh.code_combination_id
  JOIN   fa_deprn_periods dp        ON dp.book_type_code = dd.book_type_code
                                   AND dp.period_counter = dd.period_counter
  WHERE  dd.book_type_code = :s_book
  AND    dp.period_name = :p_period
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
), gl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account, SUM(b.period_net_dr - b.period_net_cr) AS total
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period  AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AN')
   || TO_CLOB('D    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
)
SELECT gl.company, gl.account, NVL(sl.total,0) AS subledger_total, gl.total AS gl_total,
       gl.total - NVL(sl.total,0) AS exception_amount
FROM   gl LEFT JOIN sl ON sl.company = gl.company AND sl.account = gl.account
WHERE  ABS(gl.total - NVL(sl.total,0)) > :p_tolerance'),
  'p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_book, s_control_accounts',
  2000,
  60,
  'IN_TEST',
  'N',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_RESERVE',
  1,
  'Fixed Assets: accumulated depreciation',
  'Fixed Assets',
  'Accumulated depreciation',
  'Each asset''s latest accumulated depreciation up to this period, by reserve account, against the GL reserve accounts.',
  TO_CLOB('WITH sl AS (
  SELECT cb.deprn_reserve_acct AS account, SUM(ds.deprn_reserve) AS total
  FROM   fa_deprn_summary ds
  JOIN   fa_additions_b ad    ON ad.asset_id = ds.asset_id
  JOIN   fa_category_books cb ON cb.category_id = ad.asset_category_id
                             AND cb.book_type_code = ds.book_type_code
  JOIN   fa_deprn_periods dp  ON dp.book_type_code = ds.book_type_code
                             AND dp.period_name = :p_period
  WHERE  ds.book_type_code = :s_book
  AND    ds.period_counter = (SELECT MAX(x.period_counter) FROM fa_deprn_summary x
                              WHERE  x.book_type_code = ds.book_type_code
                              AND    x.asset_id = ds.asset_id
                              AND    x.period_counter <= dp.period_counter)
  GROUP  BY cb.deprn_reserve_acct
), gl AS (
  SELECT cc.segment5 AS account, SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS total
  FROM   gl_balances b
  JOIN   gl_code_combinations')
   || TO_CLOB(' cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period  AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment5
)
SELECT CAST(NULL AS VARCHAR2(30)) AS company, gl.account, NVL(sl.total,0) AS subledger_total, gl.total AS gl_total,
       gl.total - NVL(sl.total,0) AS exception_amount
FROM   gl LEFT JOIN sl ON sl.account = gl.account
WHERE  ABS(gl.total - NVL(sl.total,0)) > :p_tolerance'),
  'p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_book, s_control_accounts',
  2000,
  60,
  'IN_TEST',
  'N',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'AP_OPEN',
  1,
  'Payables: open liability',
  'Payables',
  'Open balance',
  'Open payables at period end from the Subledger Accounting trial balance data (source of the AP Trial Balance report), by liability account and company, against the GL liability accounts.',
  TO_CLOB('WITH sl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account,
         -SUM(NVL(tb.acctd_unrounded_cr,0) - NVL(tb.acctd_unrounded_dr,0)) AS total
  FROM   xla_trial_balances tb
  JOIN   gl_code_combinations cc ON cc.code_combination_id = tb.code_combination_id
  WHERE  tb.ledger_id = :p_ledger_id
  AND    tb.source_application_id = 200
  AND    tb.definition_code = :s_tb_definition
  AND    tb.gl_date <= :p_period_end
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
), gl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account, SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS total
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period  AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AND    INSTR('','' || :s_control_accounts || '','', '',''')
   || TO_CLOB(' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
)
SELECT gl.company, gl.account, NVL(sl.total,0) AS subledger_total, gl.total AS gl_total,
       gl.total - NVL(sl.total,0) AS exception_amount
FROM   gl LEFT JOIN sl ON sl.company = gl.company AND sl.account = gl.account
WHERE  ABS(gl.total - NVL(sl.total,0)) > :p_tolerance'),
  'p_ledger_currency, p_ledger_id, p_period, p_period_end, p_tolerance, s_control_accounts, s_tb_definition',
  2000,
  60,
  'IN_TEST',
  'N',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'AR_OPEN',
  1,
  'Receivables: open balance',
  'Receivables',
  'Open balance',
  'Open invoices, credit memos and debit memos with a GL date up to period end, by receivable account and company, against the GL receivable accounts.',
  TO_CLOB('WITH sl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account,
         SUM(ps.acctd_amount_due_remaining) AS total
  FROM   ar_payment_schedules_all ps
  JOIN   ra_cust_trx_line_gl_dist_all gd ON gd.customer_trx_id = ps.customer_trx_id
                                        AND gd.account_class = ''REC''
                                        AND gd.latest_rec_flag = ''Y''
  JOIN   gl_code_combinations cc         ON cc.code_combination_id = gd.code_combination_id
  WHERE  ps.org_id = :s_org_id
  AND    ps.class IN (''INV'',''CM'',''DM'')
  AND    ps.status = ''OP''
  AND    ps.gl_date <= :p_period_end
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
), gl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account, SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS total
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.')
   || TO_CLOB('ledger_id = :p_ledger_id AND b.period_name = :p_period  AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
)
SELECT gl.company, gl.account, NVL(sl.total,0) AS subledger_total, gl.total AS gl_total,
       gl.total - NVL(sl.total,0) AS exception_amount
FROM   gl LEFT JOIN sl ON sl.company = gl.company AND sl.account = gl.account
WHERE  ABS(gl.total - NVL(sl.total,0)) > :p_tolerance'),
  'p_ledger_currency, p_ledger_id, p_period, p_period_end, p_tolerance, s_control_accounts, s_org_id',
  2000,
  60,
  'IN_TEST',
  'N',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'INV_VALUE',
  1,
  'Inventory: on-hand value',
  'Inventory',
  'On-hand value',
  'Inventory valuation accounting for the organization up to period end, by valuation account, against the GL inventory accounts.',
  TO_CLOB('WITH sl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account,
         SUM(mta.base_transaction_value) AS total
  FROM   mtl_transaction_accounts mta
  JOIN   gl_code_combinations cc ON cc.code_combination_id = mta.reference_account
  WHERE  mta.organization_id = :s_organization_id
  AND    mta.accounting_line_type = 1
  AND    mta.transaction_date < :p_period_end + 1
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
), gl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account, SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS total
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period  AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1')
   || TO_CLOB(', cc.segment5
)
SELECT gl.company, gl.account, NVL(sl.total,0) AS subledger_total, gl.total AS gl_total,
       gl.total - NVL(sl.total,0) AS exception_amount
FROM   gl LEFT JOIN sl ON sl.company = gl.company AND sl.account = gl.account
WHERE  ABS(gl.total - NVL(sl.total,0)) > :p_tolerance'),
  'p_ledger_currency, p_ledger_id, p_period, p_period_end, p_tolerance, s_control_accounts, s_organization_id',
  2000,
  60,
  'IN_TEST',
  'N',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'PO_ACCRUAL',
  1,
  'Purchasing: receipt accruals',
  'Purchasing',
  'Uninvoiced receipts',
  'Receipts not yet matched to an invoice, from the accrual reconciliation data, by accrual account, against the GL accrual accounts.',
  TO_CLOB('WITH sl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account,
         -SUM(NVL(r.po_balance,0) + NVL(r.ap_balance,0) + NVL(r.write_off_balance,0)) AS total
  FROM   cst_reconciliation_summary r
  JOIN   gl_code_combinations cc ON cc.code_combination_id = r.accrual_account_id
  WHERE  r.operating_unit_id = :s_org_id
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
), gl AS (
  SELECT cc.segment1 AS company, cc.segment5 AS account, SUM(b.begin_balance_dr - b.begin_balance_cr + b.period_net_dr - b.period_net_cr) AS total
  FROM   gl_balances b
  JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
  WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period  AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
  AND    INSTR('','' || :s_control_accounts || '','', '','' || cc.segment5 || '','') > 0
  GROUP  BY cc.segment1, cc.segment5
)
SELECT gl.company, gl.account, NVL(sl')
   || TO_CLOB('.total,0) AS subledger_total, gl.total AS gl_total,
       gl.total - NVL(sl.total,0) AS exception_amount
FROM   gl LEFT JOIN sl ON sl.company = gl.company AND sl.account = gl.account
WHERE  ABS(gl.total - NVL(sl.total,0)) > :p_tolerance'),
  'p_ledger_currency, p_ledger_id, p_period, p_tolerance, s_control_accounts, s_org_id',
  2000,
  60,
  'IN_TEST',
  'N',
  'AP_OPEN needs the AP trial balance definition code; check FA and inventory column choices against Ricoh''s setup in the first real-data run.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  's_control_accounts',
  'Control accounts',
  'ACCOUNT_LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  's_application_id',
  'Subledger application (Any version)',
  'NUMBER',
  NULL,
  'N',
  NULL,
  'e.g. 200 Payables, 222 Receivables, 140 Assets, 707 Cost Management',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  's_book',
  'FA book (FA versions)',
  'TEXT',
  NULL,
  'N',
  NULL,
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  's_org_id',
  'Operating unit id (AR, PO versions)',
  'NUMBER',
  NULL,
  'N',
  NULL,
  NULL,
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  's_organization_id',
  'Inventory organization id (INV version)',
  'NUMBER',
  NULL,
  'N',
  NULL,
  NULL,
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  's_tb_definition',
  'AP trial balance definition (AP version)',
  'TEXT',
  NULL,
  'N',
  NULL,
  NULL,
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  1,
  'FA cost 4,200,000.00 and GL 1510 balance 4,200,000.00',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  2,
  'GL 1510 is 12,500.00 higher than FA cost',
  'Flagged, 12,500.00', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  3,
  'Retired asset (date_ineffective set)',
  'Left out of FA total', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S02',
  'Subledger entries not transferred or posted',
  'S',
  'slitem',
  'Final subledger journal entries in the period that are not yet transferred to GL',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S02',
  'BASE',
  1,
  'Subledger entries not transferred or posted',
  NULL,
  NULL,
  'Final subledger journal entries in the period that are not yet transferred to GL',
  TO_CLOB('SELECT h.ae_header_id AS item_id,
       TO_CHAR(h.application_id) || ''-'' || TO_CHAR(h.ae_header_id) AS item_ref,
       h.accounting_date AS item_date,
       h.application_id, h.accounting_entry_status_code, h.gl_transfer_status_code,
       SUM(NVL(l.accounted_dr,0) - NVL(l.accounted_cr,0)) AS exception_amount
FROM   xla_ae_headers h
JOIN   xla_ae_lines l ON l.ae_header_id = h.ae_header_id
                     AND l.application_id = h.application_id
WHERE  h.ledger_id = :p_ledger_id AND h.period_name = :p_period
AND    INSTR('','' || :s_apps || '','', '','' || h.application_id || '','') > 0
AND    h.accounting_entry_status_code = ''F''
AND    h.gl_transfer_status_code <> ''Y''
GROUP  BY h.ae_header_id, h.application_id, h.accounting_date,
          h.accounting_entry_status_code, h.gl_transfer_status_code'),
  'p_ledger_id, p_period, s_apps',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S02',
  's_apps',
  'Subledger applications',
  'LIST',
  NULL,
  'Y',
  '200,222,140,707',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S02',
  1,
  'Final AP entry transferred',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S02',
  2,
  'Final FA entry not transferred',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S03',
  'Unaccounted subledger events',
  'S',
  'slitem',
  'Subledger events in the period that are not accounted, or are in error',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S03',
  'BASE',
  1,
  'Unaccounted subledger events',
  NULL,
  NULL,
  'Subledger events in the period that are not accounted, or are in error',
  TO_CLOB('SELECT e.event_id AS item_id,
       TO_CHAR(e.application_id) || ''-'' || e.event_type_code AS item_ref,
       e.event_date AS item_date,
       e.application_id, e.event_status_code, e.process_status_code,
       0 AS exception_amount
FROM   xla_events e
WHERE  INSTR('','' || :s_apps || '','', '','' || e.application_id || '','') > 0
AND    e.event_date BETWEEN :p_period_start AND :p_period_end
AND   ((:s_unprocessed = ''Y'' AND e.event_status_code = ''U'')
  OR   (:s_error       = ''Y'' AND e.process_status_code = ''E''))'),
  'p_period_end, p_period_start, s_apps, s_error, s_unprocessed',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S03',
  's_apps',
  'Subledger applications',
  'LIST',
  NULL,
  'Y',
  '200,222,140,707',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S03',
  's_unprocessed',
  'Include unprocessed',
  'DROPDOWN',
  'Y,N',
  'Y',
  'Y',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S03',
  's_error',
  'Include errors',
  'DROPDOWN',
  'Y,N',
  'Y',
  'Y',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S03',
  1,
  'Processed event',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S03',
  2,
  'Event with accounting error',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  'Aged open subledger items',
  'S',
  'slitem',
  'Open subledger items older than N days. One stored, tested query version per subledger and item type.',
  'PO_ACCRUAL_AGED',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  'PO_ACCRUAL_AGED',
  1,
  'Purchasing: aged receipt accruals',
  'Purchasing',
  'Receipt accruals',
  'Receipts not matched to an invoice for longer than the set number of days.',
  TO_CLOB('SELECT r.po_distribution_id AS item_id,
       TO_CHAR(r.po_distribution_id) AS item_ref,
       r.last_receipt_date AS item_date,
       r.accrual_account_id,
       NVL(r.po_balance,0) + NVL(r.ap_balance,0) + NVL(r.write_off_balance,0) AS exception_amount
FROM   cst_reconciliation_summary r
WHERE  r.operating_unit_id = :s_org_id
AND    :p_period_end - r.last_receipt_date > :s_days
AND    ABS(NVL(r.po_balance,0) + NVL(r.ap_balance,0) + NVL(r.write_off_balance,0)) >= NVL(:s_min_amount, 0)'),
  'p_period_end, s_days, s_min_amount, s_org_id',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  'AR_UNAPPLIED',
  1,
  'Receivables: unapplied receipts',
  'Receivables',
  'Unapplied receipts',
  'Customer receipts with an unapplied amount older than the set number of days.',
  TO_CLOB('SELECT cr.cash_receipt_id AS item_id,
       cr.receipt_number AS item_ref,
       cr.receipt_date AS item_date,
       ps.acctd_amount_due_remaining AS exception_amount
FROM   ar_cash_receipts_all cr
JOIN   ar_payment_schedules_all ps ON ps.cash_receipt_id = cr.cash_receipt_id
WHERE  cr.org_id = :s_org_id
AND    ps.class = ''PMT''
AND    ps.status = ''OP''
AND    ps.amount_due_remaining <> 0
AND    :p_period_end - cr.receipt_date > :s_days
AND    ABS(ps.acctd_amount_due_remaining) >= NVL(:s_min_amount, 0)'),
  'p_period_end, s_days, s_min_amount, s_org_id',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  'AP_UNPAID',
  1,
  'Payables: overdue unpaid invoices',
  'Payables',
  'Overdue invoices',
  'Validated invoices with an amount still to pay, overdue by more than the set number of days.',
  TO_CLOB('SELECT ai.invoice_id AS item_id,
       ai.invoice_num AS item_ref,
       ps.due_date AS item_date,
       ps.amount_remaining * NVL(ai.exchange_rate, 1) AS exception_amount
FROM   ap_invoices_all ai
JOIN   ap_payment_schedules_all ps ON ps.invoice_id = ai.invoice_id
WHERE  ai.org_id = :s_org_id
AND    ai.cancelled_date IS NULL
AND    ps.amount_remaining > 0
AND    :p_period_end - ps.due_date > :s_days
AND    ps.amount_remaining * NVL(ai.exchange_rate, 1) >= NVL(:s_min_amount, 0)'),
  'p_period_end, s_days, s_min_amount, s_org_id',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  's_org_id',
  'Operating unit id',
  'NUMBER',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  's_days',
  'Older than (days)',
  'NUMBER',
  NULL,
  'Y',
  '90',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'N',
  '1000',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  1,
  'Receipt accrual 120 days old, 90 allowed',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  2,
  'Receipt accrual 30 days old',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S05',
  'Manual subledger journal entries',
  'S',
  'slitem',
  'Manual journal entries created directly in Subledger Accounting (not from a transaction)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S05',
  'BASE',
  1,
  'Manual subledger journal entries',
  NULL,
  NULL,
  'Manual journal entries created directly in Subledger Accounting (not from a transaction)',
  TO_CLOB('SELECT h.ae_header_id AS item_id,
       TO_CHAR(h.application_id) || ''-'' || TO_CHAR(h.ae_header_id) AS item_ref,
       h.accounting_date AS item_date,
       h.application_id, h.description, h.created_by,
       SUM(NVL(l.accounted_dr,0) - NVL(l.accounted_cr,0)) AS exception_amount
FROM   xla_ae_headers h
JOIN   xla_ae_lines l ON l.ae_header_id = h.ae_header_id
                     AND l.application_id = h.application_id
WHERE  h.ledger_id = :p_ledger_id AND h.period_name = :p_period
AND    INSTR('','' || :s_apps || '','', '','' || h.application_id || '','') > 0
AND    h.accounting_entry_type_code = ''MANUAL''
GROUP  BY h.ae_header_id, h.application_id, h.accounting_date, h.description, h.created_by
HAVING SUM(ABS(NVL(l.accounted_dr,0))) >= :s_min_amount'),
  'p_ledger_id, p_period, s_apps, s_min_amount',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S05',
  's_apps',
  'Subledger applications',
  'LIST',
  NULL,
  'Y',
  '200,222,140,707',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S05',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '1000',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S05',
  1,
  'Manual SLA entry 25,000 in Payables',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S05',
  2,
  'Standard invoice accounting',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S06',
  'Unreconciled bank statement lines',
  'S',
  'slitem',
  'Bank statement lines still unreconciled after N days',
  'BASE',
  'Cash Management tables. Confirm Ricoh uses CE reconciliation and the status values in its release.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S06',
  'BASE',
  1,
  'Unreconciled bank statement lines',
  NULL,
  NULL,
  'Bank statement lines still unreconciled after N days',
  TO_CLOB('SELECT sl.statement_line_id AS item_id,
       sh.statement_number || ''/'' || TO_CHAR(sl.line_number) AS item_ref,
       sl.trx_date AS item_date,
       sh.bank_account_id, sl.trx_type, sl.status,
       sl.amount AS exception_amount
FROM   ce_statement_lines sl
JOIN   ce_statement_headers sh ON sh.statement_header_id = sl.statement_header_id
WHERE  sl.status = ''UNRECONCILED''
AND    sl.trx_date <= :p_period_end
AND    :p_period_end - sl.trx_date > :s_days
AND    ABS(sl.amount) >= :s_min_amount
AND   (:s_bank_accounts IS NULL OR INSTR('','' || :s_bank_accounts || '','', '','' || sh.bank_account_id || '','') > 0)'),
  'p_period_end, s_bank_accounts, s_days, s_min_amount',
  2000,
  60,
  'IN_TEST',
  'N',
  'Cash Management tables. Confirm Ricoh uses CE reconciliation and the status values in its release.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S06',
  's_bank_accounts',
  'Bank account ids',
  'LIST',
  NULL,
  'N',
  NULL,
  'Blank = all bank accounts',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S06',
  's_days',
  'Older than (days)',
  'NUMBER',
  NULL,
  'Y',
  '10',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S06',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '100',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S06',
  1,
  'Deposit 3 days old',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S06',
  2,
  'Bank charge 25 days old, unreconciled',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S07',
  'Intercompany transactions not completed',
  'S',
  'slitem',
  'Intercompany (AGIS) transactions in the period that are not complete (not approved, not transferred, or rejected)',
  'BASE',
  'Advanced Global Intercompany (FUN_) tables and status codes vary by release; confirm before enabling. Skip if Ricoh books intercompany only by manual journals (use B08).',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S07',
  'BASE',
  1,
  'Intercompany transactions not completed',
  NULL,
  NULL,
  'Intercompany (AGIS) transactions in the period that are not complete (not approved, not transferred, or rejected)',
  TO_CLOB('SELECT h.trx_id AS item_id,
       b.batch_number || ''/'' || h.trx_number AS item_ref,
       b.gl_date AS item_date,
       h.status, h.initiator_id, h.recipient_id,
       NVL(h.init_amount_dr,0) - NVL(h.init_amount_cr,0) AS exception_amount
FROM   fun_trx_headers h
JOIN   fun_trx_batches b ON b.batch_id = h.batch_id
WHERE  b.from_ledger_id = :p_ledger_id
AND    b.gl_date BETWEEN :p_period_start AND :p_period_end
AND    INSTR('','' || :s_done_statuses || '','', '','' || h.status || '','') = 0
AND    ABS(NVL(h.init_amount_dr,0) - NVL(h.init_amount_cr,0)) >= :s_min_amount'),
  'p_ledger_id, p_period_end, p_period_start, s_done_statuses, s_min_amount',
  2000,
  60,
  'IN_TEST',
  'N',
  'Advanced Global Intercompany (FUN_) tables and status codes vary by release; confirm before enabling. Skip if Ricoh books intercompany only by manual journals (use B08).', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S07',
  's_done_statuses',
  'Statuses that count as done',
  'LIST',
  NULL,
  'Y',
  'COMPLETE,XFER_AR,XFER_RECI_GL,XFER_INI_GL',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S07',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '0',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S07',
  1,
  'Intercompany invoice complete',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S07',
  2,
  'Intercompany transaction still received, not approved',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M01',
  'Unposted journals at period end',
  'M',
  'close',
  'GL batches still unposted or in error for the period',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M01',
  'BASE',
  1,
  'Unposted journals at period end',
  NULL,
  NULL,
  'GL batches still unposted or in error for the period',
  TO_CLOB('SELECT jb.je_batch_id AS item_id, jb.name AS item_ref, jb.status,
       jb.running_total_accounted_dr AS exception_amount
FROM   gl_je_batches jb
WHERE  jb.default_period_name = :p_period
AND    jb.actual_flag = ''A''
AND    EXISTS (SELECT 1 FROM gl_je_headers jh
               WHERE jh.je_batch_id = jb.je_batch_id AND jh.ledger_id = :p_ledger_id)
AND   ((:s_unposted = ''Y'' AND jb.status = ''U'')
  OR   (:s_error    = ''Y'' AND jb.status NOT IN (''U'',''P'')))'),
  'p_ledger_id, p_period, s_error, s_unposted',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M01',
  's_unposted',
  'Include unposted',
  'DROPDOWN',
  'Y,N',
  'Y',
  'Y',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M01',
  's_error',
  'Include errors',
  'DROPDOWN',
  'Y,N',
  'Y',
  'Y',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M01',
  1,
  'Posted batch',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M01',
  2,
  'Unposted batch in OCT-26',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M02',
  'Subledger periods still open',
  'M',
  'close',
  'Subledger or GL periods not closed when they should be',
  'BASE',
  'Fixed Assets periods are checked by M04; Inventory periods (ORG_ACCT_PERIODS) can be added as a version.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M02',
  'BASE',
  1,
  'Subledger periods still open',
  NULL,
  NULL,
  'Subledger or GL periods not closed when they should be',
  TO_CLOB('SELECT ps.application_id AS item_id,
       TO_CHAR(ps.application_id) || '' '' || ps.period_name AS item_ref,
       ps.closing_status AS status,
       0 AS exception_amount
FROM   gl_period_statuses ps
WHERE  ps.ledger_id = :p_ledger_id
AND    ps.period_name = :p_period
AND    INSTR('','' || :s_apps || '','', '','' || ps.application_id || '','') > 0
AND    ps.closing_status NOT IN (''C'',''P'')'),
  'p_ledger_id, p_period, s_apps',
  2000,
  60,
  'IN_TEST',
  'N',
  'Fixed Assets periods are checked by M04; Inventory periods (ORG_ACCT_PERIODS) can be added as a version.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M02',
  's_apps',
  'Applications',
  'LIST',
  NULL,
  'Y',
  '200,222,201',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M02',
  1,
  'AP period closed',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M02',
  2,
  'AR period open on workday +3',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M03',
  'Close programs failed or warned',
  'M',
  'close',
  'Close programs that ended in error or warning in the last N days',
  'BASE',
  'Program short names are examples; confirm the list of close programs Ricoh runs.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M03',
  'BASE',
  1,
  'Close programs failed or warned',
  NULL,
  NULL,
  'Close programs that ended in error or warning in the last N days',
  TO_CLOB('SELECT r.request_id AS item_id, p.concurrent_program_name AS item_ref,
       r.status_code AS status, r.actual_completion_date, r.completion_text,
       0 AS exception_amount
FROM   fnd_concurrent_requests r
JOIN   fnd_concurrent_programs p ON p.concurrent_program_id = r.concurrent_program_id
                                AND p.application_id = r.program_application_id
WHERE  INSTR('','' || :s_programs || '','', '','' || p.concurrent_program_name || '','') > 0
AND    r.phase_code = ''C''
AND    r.status_code IN (''E'',''G'')
AND    r.actual_completion_date > SYSDATE - :s_days'),
  's_days, s_programs',
  2000,
  60,
  'IN_TEST',
  'N',
  'Program short names are examples; confirm the list of close programs Ricoh runs.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M03',
  's_programs',
  'Program short names',
  'LIST',
  NULL,
  'Y',
  'XLAACCPB,XLAGLTRN,GLLEZL,GLPPOS',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M03',
  's_days',
  'Look back (days)',
  'NUMBER',
  NULL,
  'Y',
  '3',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M03',
  1,
  'Create Accounting completed normal',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M03',
  2,
  'Journal Import ended in error yesterday',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M04',
  'Depreciation not run',
  'M',
  'close',
  'Fixed asset books where depreciation has not been run for the period',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M04',
  'BASE',
  1,
  'Depreciation not run',
  NULL,
  NULL,
  'Fixed asset books where depreciation has not been run for the period',
  TO_CLOB('SELECT dp.period_counter AS item_id,
       dp.book_type_code || '' '' || dp.period_name AS item_ref,
       NVL(dp.deprn_run, ''N'') AS status,
       0 AS exception_amount
FROM   fa_deprn_periods dp
WHERE  dp.period_name = :p_period
AND    INSTR('','' || :s_books || '','', '','' || dp.book_type_code || '','') > 0
AND    NVL(dp.deprn_run, ''N'') <> ''Y'''),
  'p_period, s_books',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M04',
  's_books',
  'Asset books',
  'LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M04',
  1,
  'US CORP depreciation run for OCT-26',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M04',
  2,
  'US CORP depreciation not run',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M05',
  'Translation not current',
  'M',
  'close',
  'Ledgers whose translation to a reporting currency is not current for the period',
  'BASE',
  'Check GL_TRANSLATION_STATUSES columns and status codes in Ricoh''s release before enabling. Skip if Ricoh does not translate.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M05',
  'BASE',
  1,
  'Translation not current',
  NULL,
  NULL,
  'Ledgers whose translation to a reporting currency is not current for the period',
  TO_CLOB('SELECT ts.ledger_id AS item_id,
       ts.target_currency || '' '' || ts.period_name AS item_ref,
       ts.status,
       0 AS exception_amount
FROM   gl_translation_statuses ts
WHERE  ts.ledger_id = :p_ledger_id
AND    ts.period_name = :p_period
AND    INSTR('','' || :s_target_currencies || '','', '','' || ts.target_currency || '','') > 0
AND    NVL(ts.status, ''N'') <> ''C'''),
  'p_ledger_id, p_period, s_target_currencies',
  2000,
  60,
  'IN_TEST',
  'N',
  'Check GL_TRANSLATION_STATUSES columns and status codes in Ricoh''s release before enabling. Skip if Ricoh does not translate.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M05',
  's_target_currencies',
  'Target currencies',
  'LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M05',
  1,
  'Translation to USD current',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M05',
  2,
  'Translation not run after late journals',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M06',
  'Periods opened out of order',
  'M',
  'close',
  'GL periods left open too far in the future, or old periods reopened',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M06',
  'BASE',
  1,
  'Periods opened out of order',
  NULL,
  NULL,
  'GL periods left open too far in the future, or old periods reopened',
  TO_CLOB('SELECT ps.effective_period_num AS item_id,
       ps.period_name AS item_ref,
       ps.closing_status AS status,
       0 AS exception_amount
FROM   gl_period_statuses ps
WHERE  ps.application_id = 101
AND    ps.ledger_id = :p_ledger_id
AND    ps.adjustment_period_flag = ''N''
AND    ps.closing_status = ''O''
AND   (ps.effective_period_num > :p_period_num + :s_future_open_allowed
   OR  ps.effective_period_num < :p_period_num - :s_prior_open_allowed)'),
  'p_ledger_id, p_period_num, s_future_open_allowed, s_prior_open_allowed',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M06',
  's_future_open_allowed',
  'Future periods allowed open',
  'NUMBER',
  NULL,
  'Y',
  '1',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M06',
  's_prior_open_allowed',
  'Prior periods allowed open',
  'NUMBER',
  NULL,
  'Y',
  '1',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M06',
  1,
  'Only OCT-26 and NOV-26 open',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M06',
  2,
  'MAY-26 reopened',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  'Ratio outside expected range',
  'A',
  'group',
  'A ratio of two account groups outside a set range, by company',
  'BASE',
  'Account lists are comma-separated single accounts. For ranges, list the accounts or add a scope include.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  'BASE',
  1,
  'Ratio outside expected range',
  NULL,
  NULL,
  'A ratio of two account groups outside a set range, by company',
  TO_CLOB('SELECT cc.segment1 AS group_value,
       SUM(CASE WHEN INSTR('','' || :s_top_accounts || '','', '','' || cc.segment5 || '','') > 0 THEN b.period_net_dr - b.period_net_cr END) AS side_a,
       SUM(CASE WHEN INSTR('','' || :s_bottom_accounts || '','', '','' || cc.segment5 || '','') > 0 THEN b.period_net_dr - b.period_net_cr END) AS side_b,
       ROUND(100 * SUM(CASE WHEN INSTR('','' || :s_top_accounts || '','', '','' || cc.segment5 || '','') > 0 THEN b.period_net_dr - b.period_net_cr END)
             / NULLIF(SUM(CASE WHEN INSTR('','' || :s_bottom_accounts || '','', '','' || cc.segment5 || '','') > 0 THEN b.period_net_dr - b.period_net_cr END), 0), 1) AS ratio_pct,
       0 AS exception_amount
FROM   gl_balances b
JOIN   gl_code_combinations cc ON cc.code_combination_id = b.code_combination_id
WHERE  b.ledger_id = :p_ledger_id AND b.period_name = :p_period
AND    b.actual_flag = ''A'' AND b.currency_code = :p_ledger_currency
AND   (INSTR('','' || :s_top_accounts || '','', '','' || cc.segment5 || '','') > 0 OR INSTR('','' || :s')
   || TO_CLOB('_bottom_accounts || '','', '','' || cc.segment5 || '','') > 0)
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
            ')
   || TO_CLOB('        WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))
GROUP  BY cc.segment1
HAVING 100 * SUM(CASE WHEN INSTR('','' || :s_top_accounts || '','', '','' || cc.segment5 || '','') > 0 THEN b.period_net_dr - b.period_net_cr END)
       / NULLIF(SUM(CASE WHEN')
   || TO_CLOB(' INSTR('','' || :s_bottom_accounts || '','', '','' || cc.segment5 || '','') > 0 THEN b.period_net_dr - b.period_net_cr END), 0)
       NOT BETWEEN :s_min_pct AND :s_max_pct'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, s_bottom_accounts, s_max_pct, s_min_pct, s_top_accounts',
  2000,
  60,
  'IN_TEST',
  'N',
  'Account lists are comma-separated single accounts. For ranges, list the accounts or add a scope include.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  's_top_accounts',
  'Top accounts',
  'ACCOUNT_LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  's_bottom_accounts',
  'Bottom accounts',
  'ACCOUNT_LIST',
  NULL,
  'Y',
  NULL,
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  's_min_pct',
  'Expected from %',
  'NUMBER',
  NULL,
  'Y',
  NULL,
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  's_max_pct',
  'Expected to %',
  'NUMBER',
  NULL,
  'Y',
  NULL,
  NULL,
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  1,
  'COGS 62% of revenue, range 55 to 70',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  2,
  'COGS 81% of revenue',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  'Unusual movement vs 12-month pattern',
  'A',
  'acct',
  'Activity far from the account''s usual pattern (more than N times the usual swing)',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  'BASE',
  1,
  'Unusual movement vs 12-month pattern',
  NULL,
  NULL,
  'Activity far from the account''s usual pattern (more than N times the usual swing)',
  TO_CLOB('WITH hist AS (
  SELECT b.code_combination_id AS ccid,
         AVG(b.period_net_dr - b.period_net_cr)    AS avg_amt,
         STDDEV(b.period_net_dr - b.period_net_cr) AS std_amt
  FROM   gl_balances b
  JOIN   gl_period_statuses ps ON ps.ledger_id = b.ledger_id
                              AND ps.period_name = b.period_name
                              AND ps.application_id = 101
  WHERE  b.ledger_id = :p_ledger_id AND b.actual_flag = ''A''
  AND    b.currency_code = :p_ledger_currency
  AND    ps.start_date >= ADD_MONTHS(:p_period_start, -:s_months)
  AND    ps.start_date <  :p_period_start
  GROUP  BY b.code_combination_id
)
SELECT cc.segment1 AS company, cc.segment5 AS account, cur.code_combination_id AS ccid,
       hist.avg_amt, hist.std_amt,
       (cur.period_net_dr - cur.period_net_cr) - hist.avg_amt AS exception_amount
FROM   gl_balances cur
JOIN   hist ON hist.ccid = cur.code_combination_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = cur.code_combination_id
W')
   || TO_CLOB('HERE  cur.ledger_id = :p_ledger_id AND cur.period_name = :p_period
AND    cur.actual_flag = ''A'' AND cur.currency_code = :p_ledger_currency
AND    hist.std_amt > 0
AND    ABS((cur.period_net_dr - cur.period_net_cr) - hist.avg_amt) > :s_factor * hist.std_amt
AND    ABS((cur.period_net_dr - cur.period_net_cr) - hist.avg_amt) > :p_tolerance
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audi')
   || TO_CLOB('t_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
   ')
   || TO_CLOB('                  OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, p_period_start, p_tolerance, s_factor, s_months',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  's_months',
  'Months to compare',
  'NUMBER',
  NULL,
  'Y',
  '12',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  's_factor',
  'How far from normal',
  'NUMBER',
  NULL,
  'Y',
  '3',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  1,
  'Freight 102,000 vs usual 100,000 +/- 5,000',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  2,
  'Freight 160,000',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'Budget vs actual variance',
  'A',
  'acct',
  'Accounts whose actual activity differs from budget by more than a % and an amount',
  'BASE',
  'Needs budgets loaded in GL (GL_BALANCES actual_flag B). Skip if budgets are kept outside EBS.',
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'BASE',
  1,
  'Budget vs actual variance',
  NULL,
  NULL,
  'Accounts whose actual activity differs from budget by more than a % and an amount',
  TO_CLOB('SELECT cc.segment1 AS company, cc.segment5 AS account, act.code_combination_id AS ccid,
       act.period_net_dr - act.period_net_cr AS actual_amount,
       NVL(bud.period_net_dr - bud.period_net_cr, 0) AS budget_amount,
       (act.period_net_dr - act.period_net_cr) - NVL(bud.period_net_dr - bud.period_net_cr, 0) AS exception_amount
FROM   gl_balances act
LEFT   JOIN gl_balances bud ON bud.code_combination_id = act.code_combination_id
                           AND bud.ledger_id = act.ledger_id
                           AND bud.period_name = act.period_name
                           AND bud.currency_code = act.currency_code
                           AND bud.actual_flag = ''B''
                           AND bud.budget_version_id = :s_budget_version_id
JOIN   gl_code_combinations cc ON cc.code_combination_id = act.code_combination_id
WHERE  act.ledger_id = :p_ledger_id AND act.period_name = :p_period
AND    act.actual_flag = ''A'' AND act.currency_code = :p_ledger_currency
AND    ABS((')
   || TO_CLOB('act.period_net_dr - act.period_net_cr) - NVL(bud.period_net_dr - bud.period_net_cr, 0)) > :s_min_amount
AND    ABS((act.period_net_dr - act.period_net_cr) - NVL(bud.period_net_dr - bud.period_net_cr, 0)) > ABS(NVL(bud.period_net_dr - bud.period_net_cr, 0)) * :s_variance_pct / 100
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :')
   || TO_CLOB('p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
                  AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND c')
   || TO_CLOB('c.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, s_budget_version_id, s_min_amount, s_variance_pct',
  2000,
  60,
  'IN_TEST',
  'N',
  'Needs budgets loaded in GL (GL_BALANCES actual_flag B). Skip if budgets are kept outside EBS.', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  's_budget_version_id',
  'Budget version id',
  'NUMBER',
  NULL,
  'Y',
  NULL,
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  's_variance_pct',
  'Variance %',
  'NUMBER',
  NULL,
  'Y',
  '15',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '50000',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  1,
  'Marketing 105,000 vs budget 100,000',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  2,
  'Marketing 180,000 vs budget 100,000',
  'Flagged, 80,000.00', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A04',
  'First-digit pattern of manual amounts',
  'A',
  'group',
  'First-digit (Benford) test on manual line amounts: digits whose share differs from the expected pattern by more than a set gap',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A04',
  'BASE',
  1,
  'First-digit pattern of manual amounts',
  NULL,
  NULL,
  'First-digit (Benford) test on manual line amounts: digits whose share differs from the expected pattern by more than a set gap',
  TO_CLOB('WITH l AS (
  SELECT TO_NUMBER(SUBSTR(TO_CHAR(TRUNC(ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)))), 1, 1)) AS first_digit,
         ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) AS amt
  FROM   gl_je_lines jl
  JOIN   gl_je_headers jh ON jh.je_header_id = jl.je_header_id
  WHERE  jl.ledger_id = :p_ledger_id AND jl.period_name = :p_period  AND    jh.status = ''P'' AND jh.actual_flag = ''A''
  AND    INSTR('','' || :s_manual_sources || '','', '','' || jh.je_source || '','') > 0
  AND    ABS(NVL(jl.accounted_dr,0) - NVL(jl.accounted_cr,0)) >= 10
), n AS (SELECT COUNT(*) AS total_lines FROM l)
SELECT TO_CHAR(l.first_digit) AS group_value,
       COUNT(*) AS lines,
       ROUND(100 * COUNT(*) / n.total_lines, 1) AS actual_pct,
       ROUND(100 * LOG(10, 1 + 1 / l.first_digit), 1) AS expected_pct,
       SUM(l.amt) AS exception_amount
FROM   l CROSS JOIN n
WHERE  l.first_digit BETWEEN 1 AND 9
AND    n.total_lines >= :s_min_lines
GROUP  BY l.first_digit, n.total_lines
HAVING ABS(100 * COUN')
   || TO_CLOB('T(*) / n.total_lines - 100 * LOG(10, 1 + 1 / l.first_digit)) > :s_max_gap_pct'),
  'p_ledger_id, p_period, s_manual_sources, s_max_gap_pct, s_min_lines',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A04',
  's_manual_sources',
  'Manual sources',
  'LIST',
  NULL,
  'Y',
  'Manual,Spreadsheet,ADI',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A04',
  's_min_lines',
  'Minimum lines to test',
  'NUMBER',
  NULL,
  'Y',
  '300',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A04',
  's_max_gap_pct',
  'Allowed gap (percentage points)',
  'NUMBER',
  NULL,
  'Y',
  '4',
  NULL,
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A04',
  1,
  '1,000 manual lines close to the expected pattern',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A04',
  2,
  'Too many amounts starting with 4 (just under a 50,000 limit)',
  'Flagged, digit 4', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_CHECK_TYPES (TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, VERIFY_NOTE, STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  'Dormant account reactivated',
  'A',
  'acct',
  'Accounts with activity this period after no activity for N months',
  'BASE',
  NULL,
  'ACTIVE', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  'BASE',
  1,
  'Dormant account reactivated',
  NULL,
  NULL,
  'Accounts with activity this period after no activity for N months',
  TO_CLOB('WITH hist AS (
  SELECT b.code_combination_id AS ccid,
         SUM(ABS(b.period_net_dr) + ABS(b.period_net_cr)) AS activity
  FROM   gl_balances b
  JOIN   gl_period_statuses ps ON ps.ledger_id = b.ledger_id
                              AND ps.period_name = b.period_name
                              AND ps.application_id = 101
  WHERE  b.ledger_id = :p_ledger_id AND b.actual_flag = ''A''
  AND    b.currency_code = :p_ledger_currency
  AND    ps.start_date >= ADD_MONTHS(:p_period_start, -:s_months)
  AND    ps.start_date <  :p_period_start
  GROUP  BY b.code_combination_id
)
SELECT cc.segment1 AS company, cc.segment5 AS account, cur.code_combination_id AS ccid,
       cur.period_net_dr - cur.period_net_cr AS exception_amount
FROM   gl_balances cur
JOIN   gl_code_combinations cc ON cc.code_combination_id = cur.code_combination_id
LEFT   JOIN hist ON hist.ccid = cur.code_combination_id
WHERE  cur.ledger_id = :p_ledger_id AND cur.period_name = :p_period
AND    cur.actual_flag = ''A'' AND cu')
   || TO_CLOB('r.currency_code = :p_ledger_currency
AND    NVL(hist.activity, 0) = 0
AND    cc.creation_date < ADD_MONTHS(:p_period_start, -:s_months)
AND    ABS(cur.period_net_dr) + ABS(cur.period_net_cr) >= :s_min_amount
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''COMPANY'' AND sx.include_flag = ''Y''
                  AND   cc.segment1 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT'' AND sx.include_flag = ''Y''
    ')
   || TO_CLOB('              AND   cc.segment5 BETWEEN sx.value_from AND sx.value_to))
AND   (NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                    WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y'')
       OR EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                  WHERE sx.check_code = :p_check_code AND sx.scope_kind = ''ACCOUNT_TYPE'' AND sx.include_flag = ''Y''
                  AND   cc.account_type = sx.value_from))
AND    NOT EXISTS (SELECT 1 FROM rac_gl_audit_check_scope sx
                   WHERE sx.check_code = :p_check_code AND sx.include_flag = ''N''
                   AND ((sx.scope_kind = ''COMPANY''      AND cc.segment1 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT''      AND cc.segment5 BETWEEN sx.value_from AND sx.value_to)
                     OR (sx.scope_kind = ''ACCOUNT_TYPE'' AND cc.account_type = sx.value_from)))'),
  'p_check_code, p_ledger_currency, p_ledger_id, p_period, p_period_start, s_min_amount, s_months',
  2000,
  60,
  'IN_TEST',
  'N',
  NULL, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  's_months',
  'Quiet months',
  'NUMBER',
  NULL,
  'Y',
  '12',
  NULL,
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_SETTINGS (TYPE_CODE, SETTING_KEY, LABEL, INPUT_TYPE, ALLOWED_VALUES, REQUIRED_FLAG, DEFAULT_VALUE, HELP_TEXT, SORT_ORDER, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  's_min_amount',
  'Minimum amount',
  'AMOUNT',
  NULL,
  'Y',
  '1000',
  NULL,
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  1,
  'Account used every month',
  'Not flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_TESTS (TYPE_CODE, TEST_NO, CASE_DESC, EXPECTED_RESULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  2,
  'Account unused for 14 months, 30,000 posted',
  'Flagged', 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B01',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B02',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B03',
  'BASE',
  'E7',
  'COMPANY',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B03',
  'BASE',
  'E5',
  'COMPANY',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B04',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B05',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B06',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B07',
  'BASE',
  'E7',
  'COMPANY',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B07',
  'BASE',
  'E5',
  'COMPANY',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B08',
  'BASE',
  'E7',
  'IC_PAIR',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B09',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B10',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'B11',
  'BASE',
  'E7',
  'LEDGER_PAIR',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C01',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C02',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C03',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C03',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C03',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C04',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C05',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'C06',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J01',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J02',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J03',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J04',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J05',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J06',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J07',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J08',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  'BASE',
  'E1',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J09',
  'BASE',
  'E13',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J10',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J11',
  'BASE',
  'E10',
  'EXPECTED_JOURNAL',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'J12',
  'BASE',
  'E6',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'ANY',
  'E8',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'ANY',
  'E11',
  'ANY',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'ANY',
  'E9',
  'XLA_ENTRY',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_COST',
  'E8',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_COST',
  'E11',
  'FA',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_COST',
  'E9',
  'XLA_ENTRY',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_DEPRN',
  'E8',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_DEPRN',
  'E11',
  'FA',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_DEPRN',
  'E9',
  'XLA_ENTRY',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_RESERVE',
  'E8',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_RESERVE',
  'E11',
  'FA',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'FA_RESERVE',
  'E9',
  'XLA_ENTRY',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'AP_OPEN',
  'E8',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'AP_OPEN',
  'E11',
  'AP',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'AP_OPEN',
  'E9',
  'AP_INVOICE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'AR_OPEN',
  'E8',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'AR_OPEN',
  'E11',
  'AR',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'AR_OPEN',
  'E9',
  'AR_RECEIPT',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'INV_VALUE',
  'E8',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'INV_VALUE',
  'E11',
  'INV',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'INV_VALUE',
  'E9',
  'XLA_ENTRY',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'PO_ACCRUAL',
  'E8',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'PO_ACCRUAL',
  'E11',
  'PO',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S01',
  'PO_ACCRUAL',
  'E9',
  'PO_ACCRUAL',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S02',
  'BASE',
  'E9',
  'XLA_ENTRY',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S03',
  'BASE',
  'E9',
  'XLA_EVENT',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  'PO_ACCRUAL_AGED',
  'E9',
  'PO_ACCRUAL',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  'AR_UNAPPLIED',
  'E9',
  'AR_RECEIPT',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S04',
  'AP_UNPAID',
  'E9',
  'AP_INVOICE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S05',
  'BASE',
  'E9',
  'XLA_ENTRY',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S06',
  'BASE',
  'E9',
  'CE_LINE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'S07',
  'BASE',
  'E9',
  'FUN_TRX',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M01',
  'BASE',
  'E10',
  'BATCH',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M02',
  'BASE',
  'E10',
  'PERIOD',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M03',
  'BASE',
  'E10',
  'PROGRAM',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M04',
  'BASE',
  'E10',
  'FA_PERIOD',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M05',
  'BASE',
  'E10',
  'TRANSLATION',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'M06',
  'BASE',
  'E10',
  'PERIOD',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  'BASE',
  'E7',
  'COMPANY',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A01',
  'BASE',
  'E5',
  'COMPANY',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A02',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A03',
  'BASE',
  'E12',
  'BASE',
  7, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A04',
  'BASE',
  'E7',
  'DIGIT',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  'BASE',
  'E1',
  'BASE',
  1, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  'BASE',
  'E2',
  'BASE',
  2, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  'BASE',
  'E3',
  'BASE',
  3, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  'BASE',
  'E4',
  'BASE',
  4, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  'BASE',
  'E5',
  'BASE',
  5, 'SEED', SYSDATE, 'SEED', SYSDATE);
INSERT INTO RAC_GL_AUDIT_TYPE_EVIDENCE (TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
VALUES (
  'A05',
  'BASE',
  'E13',
  'BASE',
  6, 'SEED', SYSDATE, 'SEED', SYSDATE);

COMMIT;
