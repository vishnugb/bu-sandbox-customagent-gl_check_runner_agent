# bu-sandbox-customagent-gl_check_runner_agent

**GL Audit Agent — Check Runner** (custom LangGraph agent, level 2), built to
*Check Runner agent: tables, run flow and performance* (`agents/gl_check_runner_agent/knowledge/`) on the
GL Audit setup package (`sql/`, 29 `RAC_GL_AUDIT_*` tables, **no schema prefix**).

It runs the switched-on checks for **one ledger and one period** and saves every exception with its evidence,
signals and AI explanation in the `RAC_GL_AUDIT_*` run tables. It is called by the GL Audit assistant (level 1), the
scheduler or the **Run now** button.

* EBS and setup reads → **GLAUDIT_RO** (read only). Writes to the run tables → **GLAUDIT_WRITER**, used by plain
  Python nodes only. The AI step never gets a write tool.
* **One AI step: the Investigator.** Running SQL, signals, claim checks and saving are plain Python.
* It does not write accountant decisions or journals (`RAC_GL_AUDIT_REGISTER`, `RAC_GL_AUDIT_JOURNALS*`).

```
bu-sandbox-customagent-gl_check_runner_agent/
├── agents/gl_check_runner_agent/
│   ├── check_runner.py      the LangGraph graph: run graph + exception subgraph (nodes, Send fan-out, join)
│   ├── agent.py             level-2 entry: invoke_agent(dict | text) -> {"Response","Captions","FollowUpQuestions","RunId"}
│   ├── main.py              platform stdin mode · --run · --serve · --check-setup · --demo
│   ├── api.py               REST API + serves ui/dist
│   ├── model.py             Investigator model (azure | openai | oci | none), JSON-schema answers
│   ├── schemas/             state.py (RunState, ExceptionState) · investigation.py (answer schema) · run_input.py
│   ├── tools/
│   │   ├── db.py            GLAUDIT_RO / GLAUDIT_WRITER pools, arraysize/prefetch 1000, call_timeout, binds only
│   │   ├── writer.py        executemany, one commit per batch, sequence values in one call, CLOB setinputsizes
│   │   ├── config_loader.py step 2: 16 setup tables once, fingerprint cache, signal registry check, snapshot
│   │   ├── periods.py       p_ bind values from GL_LEDGERS / GL_PERIOD_STATUSES
│   │   ├── history.py       last run per check (NEW/OPEN/CLEARED, skip unchanged) + prior period (S21)
│   │   ├── check_exec.py    steps 3-5: check SQL, rules, tolerance, EXCEPTION_KEY, compare, skip unchanged
│   │   ├── evidence.py      step 6: TYPE_EVIDENCE list, run cache, row cap + summary
│   │   ├── signals.py       step 7: the 34 SIGNALS.PYTHON_FUNCTIONs
│   │   ├── investigator.py  step 8a: prompt, semaphore, extra queries, rules investigator (no AI key)
│   │   ├── guard.py         query guard on RAC_GL_AUDIT_APPROVED_OBJECTS
│   │   ├── claims.py        step 8b: claims checked against the evidence in memory
│   │   ├── run_cache.py     run-scoped evidence cache + per-check write buffers
│   │   ├── events.py        live progress (app / CLI)
│   │   ├── reversals.py     leaves out reversal / child journals (GL_JE_HEADERS)
│   │   ├── export.py        Excel download of exceptions (openpyxl)
│   │   └── demo_data.py · demo_setup.py   SQLite demo (sample EBS data + the sql/ scripts)
│   ├── data_dictionary/manifests/GL_CHECK_RUNNER.json
│   ├── knowledge/           the design document (PDF)
│   ├── requirements.txt · .env.example
├── sql/                     the setup package scripts 00-07, 98, 99 + catalog workbook (see sql/README.md)
├── tests/test_demo_run.py   end-to-end tests on the demo
└── ui/                      React (Vite): Run now (+ recent runs) · Exceptions (dist/ prebuilt)
```

## Try it in a minute (no Oracle, no AI keys)

```powershell
cd agents\gl_check_runner_agent
python -m venv venv; .\venv\Scripts\activate
pip install -r requirements.txt
python main.py --demo --run 2021 OCT-26          # one run in the terminal
python main.py --demo --serve                     # app on http://localhost:8001
```

The demo builds `data/demo_audit.sqlite` from the **same** `sql/01, 02, 04-07` scripts that run on Oracle, and a
sample EBS ledger *2021 US Primary* where the 12 ACTIVE checks find 17 exceptions in OCT-26 — e.g. CHK-06:
`2150 / company 110 = -50,150.00`, a 48,200.00 accrual scheduled to reverse in NOV-26 (signal S1 *Partly*, 96 %) and
3 late manual lines of 1,950.00 by JSMITH. Run it twice: every exception is OPEN and unchanged, so the earlier
evidence, signals and answers are copied and nothing is queried or investigated again.
Without AI keys the *rules investigator* answers from the signals; its claims go through the same check.
`python tests/test_demo_run.py` runs the end-to-end tests (including a simulated AI with extra queries, a guard
rejection and a claims retry).

## Run on Ricoh / Gapblue EBS

1. Database: run `sql/01`–`07` as the user that should own the tables, e.g. APPS (see `sql/README.md`), then
   `98_verify_counts.sql`. No object name is schema-qualified.
2. Logins: set `ORACLE_*`, `ORACLE_RO_*` (GLAUDIT_RO) and `ORACLE_WRITER_*` (GLAUDIT_WRITER) from the vault
   (`.env.example` lists them; a role with no password of its own falls back to `ORACLE_USERNAME`, e.g. apps).
   Both logins get `CURRENT_SCHEMA = ORACLE_CURRENT_SCHEMA` (default APPS), so the unqualified EBS and
   `RAC_GL_AUDIT_*` names resolve. Set `AUDIT_SCHEMA` only if the audit tables live in another schema.
3. Investigator: `LLM_PROVIDER=azure` with the GPT-4o deployment (or `openai`, `oci`).
4. `python main.py --check-setup` — both logins, every ACTIVE check with the SQL revision it will run, signal
   functions, AI model.
5. `python main.py --run 2021 OCT-26 [CHK-06 ...] [--trigger SCHEDULE] [--user NAME]` or `python main.py --serve`.

**APPROVED SQL only.** A real run executes the highest `REVISION_NO` with `STATUS = 'APPROVED'`. The setup package
loads every stored SQL as `IN_TEST`, so until the three tests are done `--check-setup` shows each ACTIVE check as
`[STOP] no APPROVED SQL revision` and the run ends PARTIAL/FAILED for those checks. In the Gapblue test environment set
`ALLOW_IN_TEST_SQL=true`; it is written to `RUNS.CONFIG_SNAPSHOT_JSON` and shown in the app.

Platform mode (JSON in, JSON out):
```
echo {"ledger_id": 2021, "period_name": "OCT-26", "trigger_type": "ASSISTANT", "started_by": "LPARK"} | python main.py
echo {"query": "run CHK-06 CHK-07 for US Primary OCT-26"} | python main.py
```
When the platform's RunnableConfig template arrives, `agent.run_from_config(config)` reads ledger, period and user
from `config["configurable"]`.

## The graph

```
START → start_run → load_config ─Send×checks→ run_check → checks_done ─Send×exceptions→ exception → finish_run → END
                                     exception = gather_evidence → compute_signals → investigate (AI) → verify_claims ↺ once
```

| # | Step | Node | Writes (RAC_GL_AUDIT_*) |
|---|---|---|---|
| 1 | Start run | `start_run` | `RUNS` (RUNNING, `RAC_GL_AUDIT_RUNS_S`), `AUDIT_LOG` RUN_START |
| 2 | Load configuration | `load_config` | `RUNS.CONFIG_SNAPSHOT_JSON` (checks, variants, revisions, parameters, signals) |
| 3 | Run each check | `run_check` | `AUDIT_LOG` QUERY (SQL, binds, row count, ms) |
| 4 | Compare with the last run | `run_check` | `EXCEPTIONS` NEW / OPEN (+FIRST_SEEN_RUN_ID) / CLEARED — one commit per check |
| 5 | Skip unchanged | `run_check` | copies of the earlier `EVIDENCE`, `SIGNAL_RESULTS`, `AI_ANSWERS` |
| 6 | Gather evidence | `gather_evidence` | `EVIDENCE` ORIGIN STANDARD, `AUDIT_LOG` QUERY |
| 7 | Work out signals | `compute_signals` | `SIGNAL_RESULTS` |
| 8 | Investigate, check claims | `investigate`, `verify_claims` | `EVIDENCE` ORIGIN EXTRA, `AI_ANSWERS` (one row per attempt), `AUDIT_LOG` GUARD_REJECT / AI_ANSWER |
| 9 | Finish run | `finish_run` | `RUNS` ENDED_AT, CHECKS_RUN, EXCEPTIONS_FOUND, STATUS, ERROR_TEXT; `AUDIT_LOG` RUN_END |

Evidence, signal and answer rows of a check are buffered and written with **one commit when the last exception of
that check is done** (`run_cache.py`). The graph state carries IDs and short results only; rows live in the run cache
keyed by `EXCEPTION_ID`, read by both `investigate` and `verify_claims` (the claims check never queries).
`checks_done` is the join, so `finish_run` fires once. A failing check is caught in `run_check`, logged as
CHECK_FAILED, and the run ends PARTIAL.

## Rules the code follows (build checklist)

* Highest `REVISION_NO` with `STATUS = APPROVED` per type/variant (and per evidence variant); only `CHECKS.STATUS = ACTIVE`.
* `p_check_code` is bound to every check query (the scope filter reads `RAC_GL_AUDIT_CHECK_SCOPE`); LEDGER scope rows
  decide whether a check runs for the ledger.
* s_ values = `TYPE_SETTINGS` defaults overlaid by `SETTINGS_JSON`; lists become comma strings (the SQL uses INSTR);
  a `"rules"` list runs the query once per rule, merged under one CHECK_CODE (CHK-11 runs twice).
* Only the binds a statement uses are passed; a missing required setting fails that check, not the run.
* Rows at or below `CHECKS.TOLERANCE` are dropped before anything is saved (see *Interpretations*).
* `EXCEPTION_KEY` from `SHAPES.KEY_COLUMNS`, the same way every run.
* Evidence list from `RAC_GL_AUDIT_TYPE_EVIDENCE` in SEQ order — never from SHAPE_EVIDENCE at run time.
* Every `SIGNALS.PYTHON_FUNCTION` must be registered; a missing one fails the run at load_config, not halfway.
* The AI sees only `CHECKS.ALLOWED_FIXES` and ACTIVE causes; a cause or fix outside them is a failed claim.
* Every query goes to the audit log with its row count, including guard rejections.

## Performance (what the design asks for, and where it is)

| Design | Code |
|---|---|
| Setup tables once per run, cached by a hash | `config_loader.load()` — one fingerprint query; a hit skips the 16 reads |
| Pools: GLAUDIT_RO ≈ PARALLEL_CHECKS+2, writer 2-4 | `ORACLE_RO_POOL_MAX=12`, `ORACLE_WRITER_POOL_MAX=3` |
| arraysize / prefetchrows 1000 | `db.OraclePool.read` |
| Bind, never paste; ledger as number, period as text | `db.pick_binds`, `periods.run_binds` |
| call_timeout from QUERY_TIMEOUT_SECONDS | per query (variant TIMEOUT_SECONDS first) |
| Same evidence query once per run | `RunCache.cached_query` (also de-duplicates concurrent requests) |
| Skip unchanged on rerun | `check_exec.compare` + `writer.copy_children` (INSERT … SELECT on Oracle) |
| PARALLEL_AI_CALLS semaphore | `RunCache.ai_sem` |
| Summary + top rows to the AI | `AI_PROMPT_TOP_ROWS` (default 25; add it to PARAMETERS to tune) |
| Structured output | JSON schema (`schemas/investigation.py`) |
| executemany, one commit per check; sequences in one call; CLOB sizes | `writer.Batch`, `tx.ids`, `setinputsizes` |
| Audit log buffered | written with each check's batch |
| Small graph state; checkpoint only where it helps | IDs only; `LANGGRAPH_CHECKPOINTER=none` by default |
| One check never blocks the rest | `run_check` catches, adds to `errors` |
| max concurrency | `PARALLEL_CHECKS` → LangGraph `max_concurrency` |

## Interpretations (where the document left a choice)

* **EXCEPTION_KEY** joins the shape's KEY_COLUMNS with `-` but leaves out the *measure* columns
  (`exception_amount`, `subledger_total`, `gl_total`, `status`, `item_date`) — otherwise a changed amount would look
  like a new exception. The acct key keeps `ccid` (e.g. `110-2150-12040`) because two combinations can share company
  and account. Checks with a rules list append `#R1`, `#R2`.
* **Reversal and child journals** are not exceptions: a check row whose `JE_HEADER_ID` has
  `GL_JE_HEADERS.REVERSED_JE_HEADER_ID` or `PARENT_JE_HEADER_ID` set is dropped in step 3, right after the tolerance
  filter (one lookup per 500 journals, written to the audit log with the dropped count). The API applies the same rule
  to every exception list and Excel file, so runs saved earlier are clean too. Rows without a journal (account level)
  are not affected. Switch: `EXCLUDE_REVERSAL_JOURNALS` (default `Y`, `sql/14_exclude_reversal_journals.sql`).
* **Tolerance** is not applied to `close` and `slitem` shapes: M02, M03 and S03 return `exception_amount = 0` and
  their checks have TOLERANCE 0, so the rule would drop every row.
* **CLEARED** keys are saved as rows with `RUN_STATE = CLEARED`, `STATUS = CLOSED` and the last seen amount.
* **Last run** = the latest COMPLETE/PARTIAL run for the ledger and period in which *that check* ran successfully
  (`CONFIG_SNAPSHOT_JSON.checks_ok`), so a check that failed last time does not turn everything NEW.
* **Skip unchanged** also requires the same SQL revision and an earlier AI answer.
* **Extra queries**: the AI asks in its first answer; the guarded results go back in one more call. Retries (step 8)
  do not ask again. Only `p_` binds are allowed and tables with a LEDGER_COLUMN must use `:p_ledger_id`.
* **AI_ANSWERS** gets a row per attempt; attempt 2 exists only after a failed claims check.
* Signals that the gathered evidence cannot prove (S5, S12, S20, S25, and any whose evidence was skipped) return
  `Unknown` with the reason in DETAIL_JSON instead of guessing.

## API
`GET /api/health` · `GET /api/meta` · `GET /api/periods/{ledger}` · `GET /api/checks` · `POST /api/runs` ·
`GET /api/runs` · `GET /api/runs/{id}` · `GET /api/runs/{id}/events` (SSE) · `GET /api/runs/{id}/log` ·
`GET /api/runs/{id}/export.xlsx` · `GET /api/exceptions` (filters `ledger_id`, `period_name`, `run` = latest | all | id,
`check_code`, `state`, `flag`) · `GET /api/exceptions/filters` · `GET /api/exceptions/export.xlsx` (same filters) ·
`GET /api/exceptions/{id}` (evidence, signals, answers, history, trace) · `POST /api/chat` · `POST /api/cache/clear`.
Set `AGENT_API_KEY` to require `x-api-key`.

## The app

* **Run now** — start a run; when it ends: *See the exceptions* (opens the Exceptions page filtered on that ledger,
  period and run), *Download Excel* and *Open the run*. **Recent runs** (last 8) sit at the bottom, each with
  *Exceptions* and *Excel*.
* **Exceptions** — `RAC_GL_AUDIT_EXCEPTIONS` with the latest `RAC_GL_AUDIT_AI_ANSWERS` row. Filters: ledger, period,
  run (latest run per ledger + period by default, all runs, or one run), check, state, AI answer, and a text search.
  Pick an exception on the left; the right side has *AI answer and claims*, *Evidence*, *Signals* and
  *History and trace* (prior period, earlier runs, and what happened to it in this run from the audit log).
  The filters live in the URL (`#view=exceptions&ledger=2021&period=OCT-26&run=5`), so a view can be shared.
* A run's own page (checks, timing, audit log) opens from *Recent runs* or *Open the run*; there is no separate Runs tab.
* **Excel** — sheet *Exceptions*: Check, Account number (full GL combination), Exception amount, AI comments
  (+ Period and Run when the file covers several runs); sheet *About*: run and filters.
UI development: `cd ui && npm install && npm run dev` (proxies to 8001).
