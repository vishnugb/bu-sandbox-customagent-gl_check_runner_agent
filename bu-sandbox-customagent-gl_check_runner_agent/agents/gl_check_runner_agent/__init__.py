"""
GL Audit Agent — Check Runner (level 2 custom LangGraph agent).

Runs the switched-on checks for one ledger and one period and saves every exception with its
evidence, signals and AI explanation in the RAC_GL_AUDIT_* run tables.

Design: "Check Runner agent: tables, run flow and performance" (knowledge/ folder).
  * EBS and setup reads  -> GLAUDIT_RO        (read only)
  * RAC_GL_AUDIT_* run-table writes -> GLAUDIT_WRITER (plain Python nodes only; the AI never gets a write tool)
  * One AI step: the Investigator. Everything else is plain Python.

Process settings come from environment variables (the platform injects secrets from its vault).
A local .env next to this package is read for development only. Run limits live in
RAC_GL_AUDIT_PARAMETERS, so they can be tuned without a code change.
"""

import os
from pathlib import Path

from dotenv import load_dotenv

PKG_DIR = Path(__file__).resolve().parent
ROOT_DIR = PKG_DIR.parent.parent            # repo root (holds ui/ and sql/)
load_dotenv(PKG_DIR / ".env")               # development only; never commit secrets
load_dotenv()


def _str(name: str, default: str = "") -> str:
    return os.getenv(name, default).strip().strip("'\"")


def _bool(name: str, default: str = "false") -> bool:
    return _str(name, default).lower() in ("1", "true", "yes", "y")


def _int(name: str, default: int) -> int:
    try:
        return int(_str(name, str(default)))
    except ValueError:
        return default


AGENT_NAME = "gl_check_runner_agent"
APP_VERSION = "2026-11-26 v7 (AI batching, reasons shown)"   # shown in the app footer and /api/health
AGENT_LABEL = "Check Runner"                # RAC_GL_AUDIT_AUDIT_LOG.AGENT
PROMPT_VERSION = "CR-1.0"                   # RAC_GL_AUDIT_AI_ANSWERS.PROMPT_VERSION
APP_BRAND = _str("APP_BRAND", "RICOH")
APP_TITLE = _str("APP_TITLE", "Finance AI · GL Audit · Check Runner")

# ── API server ──────────────────────────────────────────────────────────────
API_HOST = _str("API_HOST", "0.0.0.0")
API_PORT = _int("API_PORT", 8001)
AGENT_API_KEY = _str("AGENT_API_KEY")

# ── Data ────────────────────────────────────────────────────────────────────
# DEMO_MODE=true: local SQLite copy of the EBS tables + the RAC_GL_AUDIT_* tables loaded from sql/ (no Oracle).
DEMO_MODE = _bool("DEMO_MODE", "false")
DATA_DIR = Path(_str("DATA_DIR") or str(ROOT_DIR / "data"))
SQL_DIR = Path(_str("SETUP_SQL_DIR") or str(ROOT_DIR / "sql"))
# Schema of the RAC_GL_AUDIT_* tables. Empty (default) = no prefix: names resolve through the login's
# CURRENT_SCHEMA (ORACLE_CURRENT_SCHEMA, default APPS). Set it only if the tables live elsewhere.
AUDIT_SCHEMA = _str("AUDIT_SCHEMA").upper()

# Stored SQL statuses the runner may execute. Real runs: APPROVED only (checklist).
# ALLOW_IN_TEST_SQL=true is for the Gapblue test environment and the demo; it is written to
# RUNS.CONFIG_SNAPSHOT_JSON so such a run can never be mistaken for a real one.
ALLOW_IN_TEST_SQL = _bool("ALLOW_IN_TEST_SQL", "true" if DEMO_MODE else "false")

# Pool sizes (sample: PARALLEL_CHECKS + 2 = 12 for GLAUDIT_RO, 2-4 for the writer)
RO_POOL_MAX = _int("ORACLE_RO_POOL_MAX", 30)   # >= PARALLEL_AI_CALLS + a few: evidence runs for that many exceptions at once
WRITER_POOL_MAX = _int("ORACLE_WRITER_POOL_MAX", 3)

# Defaults used only when a key is missing from RAC_GL_AUDIT_PARAMETERS
PARAM_DEFAULTS = {
    "PARALLEL_CHECKS": "10", "PARALLEL_AI_CALLS": "5", "QUERY_TIMEOUT_SECONDS": "60",
    "EVIDENCE_ROW_CAP": "2000", "EVIDENCE_FETCH_MAX": "20000", "EXTRA_QUERIES_MAX": "3",
    "EXTRA_QUERY_ROW_CAP": "200", "GUARD_TIMEOUT_SECONDS": "30", "CLAIM_AMOUNT_TOLERANCE": "0.01",
    "CLAIM_RETRIES": "1", "AI_MODEL": "GPT-4o", "AI_TEMPERATURE": "0.1", "AI_TIMEOUT_SECONDS": "90",
    "RERUN_SKIP_UNCHANGED": "Y", "DEFAULT_WINDOW_DAYS": "10", "MANUAL_SOURCES": "Manual,Spreadsheet,ADI",
    "AI_PROMPT_TOP_ROWS": "25", "CONFIG_CACHE_SECONDS": "300",
    "AI_MAX_EXCEPTIONS": "0",  # 0 = every exception goes to the AI; N = only the N largest (rest: rules answer)
    "AI_FAILS_BEFORE_STOP": "3",
    "EXCLUDE_REVERSAL_JOURNALS": "Y",  # drop rows whose GL_JE_HEADERS has PARENT_JE_HEADER_ID or REVERSED_JE_HEADER_ID
    "PARALLEL_EXCEPTIONS": "60",
    "AI_BATCH_SIZE": "5",          # exceptions answered in one AI call (1 = one call per exception)
    "AI_BATCH_WAIT_MS": "1000",    # how long an exception waits for others to fill its batch   # exceptions in progress at once (evidence + signals run ahead of the AI)   # AI failures in a row before the rest of the run uses rules answers
}

# LangGraph checkpointer: none (default; nightly runs restart from RUNS/EXCEPTIONS) | memory
CHECKPOINTER = _str("LANGGRAPH_CHECKPOINTER", "none").lower()

DEFAULT_USER = _str("DEFAULT_USER", "SYSADMIN")
SQL_DEBUG_MODE = _bool("SQL_DEBUG_MODE", "false")
