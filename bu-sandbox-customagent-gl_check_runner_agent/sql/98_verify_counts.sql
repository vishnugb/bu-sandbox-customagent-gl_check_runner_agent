-- ============================================================================
-- GL Audit Agent | 98 Verify: row counts after loading (expected count in the second column)
-- Run in the schema that will own the RAC_GL_AUDIT_* tables (no schema prefix). Oracle 11.2 or later. Generated 24-Nov-2026.
-- All account numbers, books and limits in check settings are SAMPLE values.
-- ============================================================================
SET DEFINE OFF
SET SQLBLANKLINES ON

SELECT 'RAC_GL_AUDIT_FAMILIES' AS table_name, 6 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_FAMILIES) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_SHAPES' AS table_name, 6 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_SHAPES) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_FIX_TYPES' AS table_name, 8 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_FIX_TYPES) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_CAUSES' AS table_name, 29 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_CAUSES) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_PARAMETERS' AS table_name, 16 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_PARAMETERS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_SEGMENT_MAP' AS table_name, 10 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_SEGMENT_MAP) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_APPROVED_OBJECTS' AS table_name, 49 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_APPROVED_OBJECTS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_EVIDENCE_QUERIES' AS table_name, 13 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_EVIDENCE_QUERIES) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_EVIDENCE_VARIANTS' AS table_name, 33 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_EVIDENCE_VARIANTS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_SHAPE_EVIDENCE' AS table_name, 16 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_SHAPE_EVIDENCE) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_SIGNALS' AS table_name, 34 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_SIGNALS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_SIGNAL_EVIDENCE' AS table_name, 46 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_SIGNAL_EVIDENCE) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_SHAPE_SIGNALS' AS table_name, 41 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_SHAPE_SIGNALS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_CHECK_TYPES' AS table_name, 47 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_CHECK_TYPES) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_TYPE_VARIANTS' AS table_name, 56 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_TYPE_VARIANTS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_TYPE_SETTINGS' AS table_name, 110 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_TYPE_SETTINGS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_TYPE_TESTS' AS table_name, 101 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_TYPE_TESTS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_TYPE_EVIDENCE' AS table_name, 154 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_TYPE_EVIDENCE) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_CHECKS' AS table_name, 61 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_CHECKS) AS actual_rows FROM dual
UNION ALL
SELECT 'RAC_GL_AUDIT_CHECK_SCOPE' AS table_name, 17 AS expected_rows, (SELECT COUNT(*) FROM RAC_GL_AUDIT_CHECK_SCOPE) AS actual_rows FROM dual;
