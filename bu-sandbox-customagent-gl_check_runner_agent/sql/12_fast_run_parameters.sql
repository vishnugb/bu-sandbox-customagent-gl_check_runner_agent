-- 12_fast_run_parameters.sql
-- Settings for a run of about 1 minute (instead of 2-7 minutes).
-- The time goes almost all to the AI calls, so these settings cut the number of AI calls
-- and make more of them run at the same time.
-- LAST_UPDATE_DATE = SYSDATE makes the agent reload the settings on the next run.

-- 1. Run up to 25 AI calls at the same time (was 5).
--    If the log shows "429" / "TooManyRequests" from OCI, lower this to 15.
UPDATE RAC_GL_AUDIT_PARAMETERS
   SET PARAM_VALUE = '25', LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE PARAM_KEY = 'PARALLEL_AI_CALLS';

-- 2. No extra queries from the AI (was 3). Saves the second AI call per exception.
UPDATE RAC_GL_AUDIT_PARAMETERS
   SET PARAM_VALUE = '0', LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE PARAM_KEY = 'EXTRA_QUERIES_MAX';

-- 3. Give up on one AI call after 45 s (was 90). That exception is marked "needs investigation".
UPDATE RAC_GL_AUDIT_PARAMETERS
   SET PARAM_VALUE = '45', LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE PARAM_KEY = 'AI_TIMEOUT_SECONDS';

-- 4. Only the 25 largest exceptions (by amount) go to the AI; the rest get the rules answer
--    (signals + likely causes, no AI, instant). 0 = no limit.
MERGE INTO RAC_GL_AUDIT_PARAMETERS p
USING (SELECT 'AI_MAX_EXCEPTIONS' k, '25' v FROM dual) x
   ON (p.PARAM_KEY = x.k)
 WHEN MATCHED THEN UPDATE SET p.PARAM_VALUE = x.v, p.LAST_UPDATED_BY = 'GAPBLUE', p.LAST_UPDATE_DATE = SYSDATE
 WHEN NOT MATCHED THEN INSERT (PARAM_KEY, PARAM_VALUE, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE)
      VALUES (x.k, x.v, 'Only the N largest new or changed exceptions go to the AI; the rest get the rules answer. 0 = all.',
              'GAPBLUE', SYSDATE, 'GAPBLUE', SYSDATE);

-- 5. Keep: skip unchanged exceptions on a rerun (no AI call for them).
UPDATE RAC_GL_AUDIT_PARAMETERS
   SET PARAM_VALUE = 'Y', LAST_UPDATED_BY = 'GAPBLUE', LAST_UPDATE_DATE = SYSDATE
 WHERE PARAM_KEY = 'RERUN_SKIP_UNCHANGED';

COMMIT;

-- Check
SELECT PARAM_KEY, PARAM_VALUE, LAST_UPDATE_DATE
  FROM RAC_GL_AUDIT_PARAMETERS
 WHERE PARAM_KEY IN ('PARALLEL_AI_CALLS', 'EXTRA_QUERIES_MAX', 'AI_TIMEOUT_SECONDS',
                     'AI_MAX_EXCEPTIONS', 'RERUN_SKIP_UNCHANGED', 'CLAIM_RETRIES')
 ORDER BY PARAM_KEY;

-- Undo (back to the old, slower settings):
-- UPDATE RAC_GL_AUDIT_PARAMETERS SET PARAM_VALUE = '5',  LAST_UPDATE_DATE = SYSDATE WHERE PARAM_KEY = 'PARALLEL_AI_CALLS';
-- UPDATE RAC_GL_AUDIT_PARAMETERS SET PARAM_VALUE = '3',  LAST_UPDATE_DATE = SYSDATE WHERE PARAM_KEY = 'EXTRA_QUERIES_MAX';
-- UPDATE RAC_GL_AUDIT_PARAMETERS SET PARAM_VALUE = '90', LAST_UPDATE_DATE = SYSDATE WHERE PARAM_KEY = 'AI_TIMEOUT_SECONDS';
-- UPDATE RAC_GL_AUDIT_PARAMETERS SET PARAM_VALUE = '0',  LAST_UPDATE_DATE = SYSDATE WHERE PARAM_KEY = 'AI_MAX_EXCEPTIONS';
-- COMMIT;
