"""
LangGraph state. Keep it small: IDs and short results, never evidence rows. Evidence lives in the
run cache (tools/run_cache.py), keyed by EXCEPTION_ID. If a checkpointer is on, LangGraph saves the
whole state after every node, so rows in the state would make every save slow.
"""

import operator
from typing import Annotated, Optional, TypedDict


class RunState(TypedDict, total=False):
    run_id: int
    ledger_id: int
    period_name: str
    trigger_type: str             # SCHEDULE, EVENT, RUN_NOW, ASSISTANT
    started_by: str
    check_codes: Optional[list]   # optional subset; None = every ACTIVE check
    config_key: Optional[str]     # key into the in-memory config cache, not the config itself
    check_results: Annotated[list[dict], operator.add]       # per check: code, rows, errors, ms
    exception_results: Annotated[list[dict], operator.add]   # per exception: id, outcome, claims
    errors: Annotated[list[str], operator.add]


class ExceptionState(TypedDict, total=False):
    run_id: int
    exception_id: int
    check_code: str
    shape_code: str
    evidence_ref: str             # key into the run's evidence cache
    signals: list[dict]           # small: code, value, amount, ref
    answer: Optional[dict]
    attempt_no: int
    failed_claims: list[dict]
    error: Optional[str]          # set by a node that failed; later nodes skip, the exception is still closed
    exception_results: Annotated[list[dict], operator.add]   # the subgraph's only output to the run graph


class ExceptionOutput(TypedDict, total=False):
    exception_results: Annotated[list[dict], operator.add]
