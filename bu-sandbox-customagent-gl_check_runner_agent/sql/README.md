# sql/ — the GL Audit Agent setup package (29 tables, no schema prefix)

These are the scripts from `GL_Audit_Agent_setup_package_1.zip` with two changes:

* **No IKNCU schema.** Every `IKNCU.` prefix is removed — in the DDL, the grants, the seeds and inside the stored
  check SQL (`rac_gl_audit_check_scope`). Run the scripts as the user that should own the tables (e.g. APPS);
  the agent finds them through `CURRENT_SCHEMA` (`ORACLE_CURRENT_SCHEMA`). The writer login is called
  `GLAUDIT_WRITER` (was `IKNCU_GLA_WRITER`); change it in `03_grants.sql` and `ORACLE_WRITER_USERNAME` if needed.
* **One fix in `04_seed_reference.sql`** (below).

If the original scripts were already loaded with the IKNCU prefix, reload `06_seed_check_types.sql`: the stored
check SQL itself referred to `ikncu.rac_gl_audit_check_scope`.

The Check Runner reads the setup tables and writes the run tables; the demo
(`main.py --demo`) loads these same files into SQLite, so the demo and Oracle use the same seed data.

| # | Script | Run as |
|---|---|---|
| 01 | `01_create_setup_tables.sql` — 20 setup tables | table owner |
| 02 | `02_create_run_tables.sql` — 9 run tables and sequences | table owner |
| 03 | `03_grants.sql` — GLAUDIT_RO (select) and GLAUDIT_WRITER (select, insert, update) | table owner / DBA |
| 04-07 | seeds: reference, evidence and signals, check types, checks | table owner |
| 98 | `98_verify_counts.sql` — expected vs actual rows | any |
| 00 / 99 | reset data / drop all (test environments only) | table owner |

## Fix in 04_seed_reference.sql

The 49 `INSERT INTO RAC_GL_AUDIT_APPROVED_OBJECTS` statements did not supply `CREATED_BY`,
`CREATION_DATE`, `LAST_UPDATED_BY`, `LAST_UPDATE_DATE`. `CREATED_BY` and `LAST_UPDATED_BY` are `NOT NULL` with no
default, so the first of those inserts fails with ORA-01400 and, because the script starts with
`WHENEVER SQLERROR EXIT FAILURE ROLLBACK`, the whole of script 04 is rolled back. The copy here adds
`'SEED', SYSDATE, 'SEED', SYSDATE` to each of those inserts, as every other seed row has.

## What the Check Runner needs beyond these scripts

* GLAUDIT_RO also needs SELECT on the EBS objects used by the stored SQL (the list in
  `RAC_GL_AUDIT_APPROVED_OBJECTS` covers them). Both logins reach EBS and RAC_GL_AUDIT_* names unqualified
  because the agent sets `CURRENT_SCHEMA` to `ORACLE_CURRENT_SCHEMA` (default `APPS`); if the audit tables are in a
  different schema from EBS, set `AUDIT_SCHEMA` (prefix for the agent's own SQL) or create synonyms.
* Stored SQL loads as `IN_TEST`. Real runs execute `APPROVED` revisions only; move a variant to APPROVED after the
  three tests (automatic, SQL review, finance confirmation).

## 10_vision_coa_revision2.sql (Gapblue Vision test only)

Adds revision 2 of every stored SQL that reads `cc.segmentN`, mapped to the Vision ledger 22 chart of
accounts (SEGMENT1 Company, SEGMENT2 Department, SEGMENT3 Account, SEGMENT4 Intercompany). With
`ALLOW_IN_TEST_SQL=true` the Check Runner runs revision 2. Never run it at Ricoh. The undo statements are at the
end of the script. The check settings (account lists and ranges such as 1590-1599, 2150, 4000-4999) are Ricoh
sample values: change them in RAC_GL_AUDIT_CHECKS.SETTINGS_JSON / RAC_GL_AUDIT_CHECK_SCOPE for Vision accounts.
