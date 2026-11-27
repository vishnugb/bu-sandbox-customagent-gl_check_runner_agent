-- 14_exclude_reversal_journals.sql
-- Reversal and child journals are not audit exceptions.
-- Y (default, also when this row is missing): check rows whose journal has GL_JE_HEADERS.REVERSED_JE_HEADER_ID or
-- PARENT_JE_HEADER_ID set are dropped before saving, and the app / Excel leave them out of every exception list.
-- N: keep them.
MERGE INTO RAC_GL_AUDIT_PARAMETERS p
USING (SELECT 'EXCLUDE_REVERSAL_JOURNALS' k, 'Y' v FROM dual) x
   ON (p.PARAM_KEY = x.k)
 WHEN MATCHED THEN UPDATE SET p.PARAM_VALUE = x.v, p.LAST_UPDATED_BY = 'GAPBLUE', p.LAST_UPDATE_DATE = SYSDATE
 WHEN NOT MATCHED THEN INSERT (PARAM_KEY, PARAM_VALUE, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
      VALUES (x.k, x.v, 'Y = leave out journals with REVERSED_JE_HEADER_ID or PARENT_JE_HEADER_ID set (GL_JE_HEADERS)',
              'GAPBLUE', SYSDATE, 'GAPBLUE', SYSDATE);
COMMIT;

-- Which journals of a period would be left out:
-- SELECT je_header_id, name, je_source, je_category, parent_je_header_id, reversed_je_header_id
--   FROM gl_je_headers
--  WHERE ledger_id = :ledger_id AND period_name = :period
--    AND (parent_je_header_id IS NOT NULL OR reversed_je_header_id IS NOT NULL);
