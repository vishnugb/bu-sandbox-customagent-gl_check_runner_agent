-- ============================================================================
-- GL Audit Agent | 10 Vision chart of accounts: revision 2 of the stored SQL (GAPBLUE TEST ONLY)
-- Run in the schema that owns the RAC_GL_AUDIT_* tables (e.g. APPS). Never run at Ricoh.
--
-- The stored SQL (revision 1) uses Ricoh's 10-segment chart of accounts (account = SEGMENT5).
-- The Vision ledger 22 chart of accounts has 4 segments:
--   SEGMENT1 Company, SEGMENT2 Department, SEGMENT3 Account, SEGMENT4 Intercompany
-- This script copies every type and evidence variant that reads cc.segmentN into REVISION_NO = 2
-- (STATUS IN_TEST) with the segments mapped:
--   Ricoh SEGMENT1 company      -> SEGMENT1          Ricoh SEGMENT5 account      -> SEGMENT3
--   Ricoh SEGMENT4 department   -> SEGMENT2          Ricoh SEGMENT10 intracompany-> SEGMENT4
--   Ricoh SEGMENT2/3/6/7/8/9 (business unit, location, channel, product, affiliate, project) -> NULL
-- It also excludes SUMMARY accounts from every GL_BALANCES query (cc.summary_flag = 'N'): Vision has
-- summary templates whose rolled-up balances otherwise show up as huge exceptions.
-- If you already ran an earlier copy of this script, run the undo statements at the end first.
-- The Check Runner runs the highest runnable revision, so with ALLOW_IN_TEST_SQL=true it picks rev 2.
-- Safe to run twice (rows that already exist are skipped). To undo: see the end of this script.
-- ============================================================================
SET DEFINE OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

-- Check types
INSERT INTO RAC_GL_AUDIT_TYPE_VARIANTS (TYPE_CODE, VARIANT_KEY, REVISION_NO, NAME, SUBLEDGER, MEASURE, ABOUT, SQL_TEXT, BINDS, ROW_CAP, TIMEOUT_SECONDS, STATUS, AUTO_TEST_PASSED, NOTES, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
SELECT v.TYPE_CODE,
       v.VARIANT_KEY,
       2,
       v.NAME,
       v.SUBLEDGER,
       v.MEASURE,
       v.ABOUT,
       REGEXP_REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(v.SQL_TEXT, 'cc.segment10', '#S10#'), 'cc.segment1', '#S1#'), 'cc.segment2', '#S2#'), 'cc.segment3', '#S3#'), 'cc.segment4', '#S4#'), 'cc.segment5', '#S5#'), 'cc.segment6', '#S6#'), 'cc.segment7', '#S7#'), 'cc.segment8', '#S8#'), 'cc.segment9', '#S9#'), '#S1#', 'cc.segment1'), '#S2#', 'CAST(NULL AS VARCHAR2(25))'), '#S3#', 'CAST(NULL AS VARCHAR2(25))'), '#S4#', 'cc.segment2'), '#S5#', 'cc.segment3'), '#S6#', 'CAST(NULL AS VARCHAR2(25))'), '#S7#', 'CAST(NULL AS VARCHAR2(25))'), '#S8#', 'CAST(NULL AS VARCHAR2(25))'), '#S9#', 'CAST(NULL AS VARCHAR2(25))'), '#S10#', 'cc.segment4'),
         '(cc\.code_combination_id = (b|cur|nowb|act)\.code_combination_id)', '\1 AND cc.summary_flag = ''N'''),
       v.BINDS,
       v.ROW_CAP,
       v.TIMEOUT_SECONDS,
       'IN_TEST',
       'N',
       'Vision 4-segment COA (ledger 22): copy of revision 1 with segments mapped, summary accounts excluded',
       'GAPBLUE_VISION',
       SYSDATE,
       'GAPBLUE_VISION',
       SYSDATE
FROM   RAC_GL_AUDIT_TYPE_VARIANTS v
WHERE  v.REVISION_NO = 1
AND    INSTR(v.SQL_TEXT, 'cc.segment') > 0
AND    NOT EXISTS (SELECT 1 FROM RAC_GL_AUDIT_TYPE_VARIANTS x WHERE x.TYPE_CODE = v.TYPE_CODE AND x.VARIANT_KEY = v.VARIANT_KEY AND x.REVISION_NO = 2);

-- Evidence queries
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

-- What was added (expect 35 type variants and 14 evidence variants)
SELECT 'TYPE_VARIANTS' AS t, COUNT(*) AS revision_2_rows FROM RAC_GL_AUDIT_TYPE_VARIANTS WHERE REVISION_NO = 2
UNION ALL
SELECT 'EVIDENCE_VARIANTS', COUNT(*) FROM RAC_GL_AUDIT_EVIDENCE_VARIANTS WHERE REVISION_NO = 2;

-- To undo (back to the Ricoh SQL):
-- DELETE FROM RAC_GL_AUDIT_TYPE_VARIANTS     WHERE REVISION_NO = 2 AND CREATED_BY = 'GAPBLUE_VISION';
-- DELETE FROM RAC_GL_AUDIT_EVIDENCE_VARIANTS WHERE REVISION_NO = 2 AND CREATED_BY = 'GAPBLUE_VISION';
-- COMMIT;
