-- 13_signal_rules.sql
-- Moves 11 signals from Python to rules stored in the table (RAC_GL_AUDIT_SIGNALS.RULE_JSON).
-- PYTHON_FUNCTION = 'generic_rule' means: read the logic from RULE_JSON. The settings (manual_sources,
-- share_pct, ...) stay in DEFAULT_PARAMS_JSON and can still be changed there.
-- The rule can only use fixed building blocks (see signals.py, generic_rule). No code is run from the table.
--
-- ORDER: first copy the new signals.py and config_loader.py and restart the agent, THEN run this script.
-- (Old code does not know generic_rule and would stop the run.)
-- LAST_UPDATE_DATE = SYSDATE makes the agent reload the setup on the next run.

SET DEFINE OFF

-- 1. New column for the rule (skipped if it is already there)
DECLARE
  n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM user_tab_columns
   WHERE table_name = 'RAC_GL_AUDIT_SIGNALS' AND column_name = 'RULE_JSON';
  IF n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE RAC_GL_AUDIT_SIGNALS ADD (RULE_JSON VARCHAR2(4000))';
    EXECUTE IMMEDIATE 'COMMENT ON COLUMN RAC_GL_AUDIT_SIGNALS.RULE_JSON IS ''Signal logic as a rule, used when PYTHON_FUNCTION = generic_rule''';
  END IF;
END;
/

-- 2. The 11 signals as rules
-- S2 (was s02_manual_journal)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"any_match","from":[{"evidence":"E6","shape":"line","row":"first","amount":"exception","ref":"E6 row 1","count_detail":false,"detail":{"source":"first.je_source"}},{"evidence":"E1"}],"where":[{"col":"je_source","op":"in","value":"$manual_sources"}]}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S2';
-- S7 (was s07_round_amount)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"any_match","defaults":{"round_to":1000,"min_amount":10000},"from":[{"evidence":"EXCEPTION","shape":"line","amount":"exception","ref":"exception row","count_detail":false,"where":[{"col":"abs_amount","op":"ge","value":"$min_amount"},{"col":"abs_amount","op":"round_to","value":"$round_to"}]},{"evidence":"E1"}],"where":[{"col":{"max":["accounted_dr","accounted_cr"]},"op":"ge","value":"$min_amount"},{"col":{"max":["accounted_dr","accounted_cr"]},"op":"round_to","value":"$round_to"}]}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S7';
-- S8 (was s08_posted_late)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"any_match","defaults":{"days_allowed":3},"from":[{"evidence":"E6","shape":"line"},{"evidence":"E1"}],"where":[{"col":"posted_date","op":"date_ge","value":{"date":"$p_period_end","add_days":{"calc":"$days_allowed + 1"}}}],"detail":{"allowed_until":{"date":"$p_period_end","add_days":{"calc":"$days_allowed + 1"}}}}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S8';
-- S9 (was s09_one_line_explains)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"top_share","defaults":{"share_pct":80},"from":[{"evidence":"E1"}],"detail":{"journal":"top.journal"},"unknown_text":"period lines (E1) not gathered"}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S9';
-- S11 (was s11_same_preparer_approver)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"compare_fields","from":[{"evidence":"E6"}],"col_a":"preparer","col_b":"approval_attribute","empty_b_unknown":"no approver name on the journal (approval field empty)","unknown_text":"whole journal (E6) not gathered","detail":{"preparer":"first.preparer","approver":"first.approval_attribute"}}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S11';
-- S15 (was s15_one_part_explains)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"top_share","defaults":{"share_pct":80},"from":[{"evidence":"E7"}],"unknown_text":"group breakdown (E7) not gathered"}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S15';
-- S18 (was s18_diff_equals_manual)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"sum_vs_amount","defaults":{"match_pct":1},"from":[{"evidence":"E8"}],"where":[{"col":"part","op":"eq","value":"Manual or other","exact":true}],"value_col":"amount","unknown_text":"GL side split (E8) not gathered"}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S18';
-- S19 (was s19_diff_equals_untransferred)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"sum_vs_amount","defaults":{"match_pct":1},"from":[{"evidence":"E11","need_col":"gl_transfer_status_code"},{"evidence":"E9","need_col":"gl_transfer_status_code"}],"where":[{"col":"gl_transfer_status_code","op":"not_in","value":"Y","exact":true}],"unknown_text":"no subledger entries with a GL transfer status in the evidence"}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S19';
-- S23 (was s23_error_present)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"any_match","from":[{"evidence":"E9"}],"amount":"none","count_detail":false,"any":[{"col":"encoded_msg","op":"not_empty"},{"col":"message_number","op":"not_empty"},{"col":"process_status_code","op":"in","value":"E,I"}],"unknown_text":"subledger item detail (E9) not gathered"}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S23';
-- S27 (was s27_blocks_close)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"field_check","amount":"none","ref":"exception row","any":[{"col":"check.severity","op":"eq","value":"HIGH","exact":true},{"col":"row.status","op":"in","value":"ERROR,E,U,OPEN,UNPOSTED,FAILED"}],"detail":{"status":"row.status","severity":"check.severity"}}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S27';
-- S30 (was s30_under_limit)
UPDATE RAC_GL_AUDIT_SIGNALS
   SET PYTHON_FUNCTION = 'generic_rule',
       RULE_JSON = '{"type":"field_check","defaults":{"limit":50000,"band_pct":5},"ref":"exception row","where":[{"col":"abs_amount","op":"ge","value":{"calc":"$limit * (1 - $band_pct / 100)"}},{"col":"abs_amount","op":"lt","value":"$limit"}],"detail":{"limit":"$limit"}}',
       LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE SIGNAL_CODE = 'S30';
COMMIT;

-- 3. Check: 11 rows with generic_rule and a rule
SELECT SIGNAL_CODE, NAME, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, RULE_JSON
  FROM RAC_GL_AUDIT_SIGNALS
 ORDER BY TO_NUMBER(SUBSTR(SIGNAL_CODE, 2));

-- Undo (back to the Python functions; RULE_JSON can stay, it is ignored):
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's02_manual_journal', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S2';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's07_round_amount', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S7';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's08_posted_late', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S8';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's09_one_line_explains', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S9';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's11_same_preparer_approver', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S11';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's15_one_part_explains', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S15';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's18_diff_equals_manual', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S18';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's19_diff_equals_untransferred', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S19';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's23_error_present', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S23';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's27_blocks_close', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S27';
-- UPDATE RAC_GL_AUDIT_SIGNALS SET PYTHON_FUNCTION = 's30_under_limit', LAST_UPDATE_DATE = SYSDATE WHERE SIGNAL_CODE = 'S30';
-- COMMIT;
