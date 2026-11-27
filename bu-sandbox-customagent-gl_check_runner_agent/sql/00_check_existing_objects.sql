-- Run as APPS BEFORE 01/02: lists RAC_GL_AUDIT_* objects that already exist (e.g. from the
-- prompt v2.4 Check Runner or the Check Builder). 01 and 02 stop on the first name that is
-- already used (ORA-00955), so clashing tables must be renamed or dropped first.
SELECT object_name, object_type, created, last_ddl_time
FROM   user_objects
WHERE  object_name LIKE 'RAC_GL_AUDIT%' OR object_name LIKE 'RAC_GLA%'
ORDER  BY object_type, object_name;

-- Names the new package creates that already exist (these are the clashes):
SELECT o.object_name, o.object_type
FROM   user_objects o
WHERE  o.object_name IN (
 'RAC_GL_AUDIT_FAMILIES','RAC_GL_AUDIT_SHAPES','RAC_GL_AUDIT_CHECK_TYPES','RAC_GL_AUDIT_TYPE_VARIANTS',
 'RAC_GL_AUDIT_TYPE_SETTINGS','RAC_GL_AUDIT_TYPE_TESTS','RAC_GL_AUDIT_EVIDENCE_QUERIES','RAC_GL_AUDIT_EVIDENCE_VARIANTS',
 'RAC_GL_AUDIT_SHAPE_EVIDENCE','RAC_GL_AUDIT_TYPE_EVIDENCE','RAC_GL_AUDIT_SIGNALS','RAC_GL_AUDIT_SIGNAL_EVIDENCE',
 'RAC_GL_AUDIT_SHAPE_SIGNALS','RAC_GL_AUDIT_FIX_TYPES','RAC_GL_AUDIT_CAUSES','RAC_GL_AUDIT_CHECKS','RAC_GL_AUDIT_CHECK_SCOPE',
 'RAC_GL_AUDIT_SEGMENT_MAP','RAC_GL_AUDIT_PARAMETERS','RAC_GL_AUDIT_APPROVED_OBJECTS','RAC_GL_AUDIT_RUNS',
 'RAC_GL_AUDIT_EXCEPTIONS','RAC_GL_AUDIT_EVIDENCE','RAC_GL_AUDIT_SIGNAL_RESULTS','RAC_GL_AUDIT_AI_ANSWERS',
 'RAC_GL_AUDIT_REGISTER','RAC_GL_AUDIT_JOURNALS','RAC_GL_AUDIT_JOURNAL_LINES','RAC_GL_AUDIT_AUDIT_LOG',
 'RAC_GL_AUDIT_RUNS_S','RAC_GL_AUDIT_EXCEPTIONS_S','RAC_GL_AUDIT_EVIDENCE_S','RAC_GL_AUDIT_SIGNAL_RESULTS_S',
 'RAC_GL_AUDIT_AI_ANSWERS_S','RAC_GL_AUDIT_REGISTER_S','RAC_GL_AUDIT_JOURNALS_S','RAC_GL_AUDIT_AUDIT_LOG_S')
ORDER  BY o.object_type, o.object_name;

-- To keep old tables, generate renames (review before running; the Check Builder may still use some of them):
SELECT 'ALTER TABLE ' || table_name || ' RENAME TO ' || SUBSTR(table_name, 1, 26) || '_V24;' AS rename_stmt
FROM   user_tables WHERE table_name LIKE 'RAC_GL_AUDIT%' ORDER BY table_name;

-- Vision check: which segment holds the natural account in this ledger's chart of accounts?
SELECT l.ledger_id, l.name, s.segment_num, s.application_column_name, s.segment_name
FROM   gl_ledgers l, fnd_id_flex_segments s
WHERE  s.application_id = 101 AND s.id_flex_code = 'GL#' AND s.id_flex_num = l.chart_of_accounts_id
AND    l.name = 'Vision Corporation (UK)'
ORDER  BY s.segment_num;
