"""
The Check Runner graph (LangGraph): one outer graph for the run, one subgraph per exception.

    START -> start_run -> load_config -(Send per check)-> run_check -> checks_done
          -(Send per new/changed exception)-> exception [gather_evidence -> compute_signals ->
             investigate -> verify_claims -(retry once)-> investigate] -> finish_run -> END

  start_run           Python  RUNS (RUNNING) + RUN_START                     writer
  load_config         Python  16 setup tables once, history, CONFIG_SNAPSHOT  GLAUDIT_RO read, RUNS update
  run_check           Python  check SQL, tolerance, keys, NEW/OPEN/CLEARED,   EBS read, EXCEPTIONS (+copies)
                              skip unchanged
  checks_done         Python  join: waits for every run_check branch (finish_run fires once)
  gather_evidence     Python  evidence SQL (run cache)                        EBS read, EVIDENCE
  compute_signals     Python  signal functions                                SIGNAL_RESULTS
  investigate         AI      cause + fix, may request guarded extra queries  EVIDENCE (EXTRA)
  verify_claims       Python  claims vs evidence in memory, one retry         AI_ANSWERS
  finish_run          Python  totals and status                               RUNS, RUN_END

Fan-out uses LangGraph's Send; max_concurrency = PARALLEL_CHECKS. Errors inside run_check or an
exception are caught, added to errors, and the run carries on (ends PARTIAL).
"""

from __future__ import annotations

import functools
import json
import logging
import threading
import time
import traceback
from typing import Any, Dict, List, Optional

from langgraph.graph import END, START, StateGraph
from langgraph.types import Send

import gl_check_runner_agent as settings
from gl_check_runner_agent.schemas.state import ExceptionOutput, ExceptionState, RunState
from gl_check_runner_agent.tools import (check_exec, claims, config_loader, db, events, evidence, history,
                                         investigator, periods, run_cache, signals, writer)

logger = logging.getLogger(__name__)


def timed(node: str):
    """Adds the node's duration to the run's step timings (shown as the 6 main steps)."""
    def deco(fn):
        @functools.wraps(fn)                # keeps the signature LangGraph inspects
        def wrapper(state, *a, **kw):
            t0 = time.time()
            try:
                return fn(state, *a, **kw)
            finally:
                rid = (state or {}).get("run_id")
                try:
                    if rid:
                        run_cache.get(rid).add_time(node, (time.time() - t0) * 1000)
                except KeyError:
                    pass                     # finish_run has already dropped the run cache
        return wrapper
    return deco


def _secs(v) -> str:
    """0.004 -> '4 ms', 0.05 -> '50 ms', 2.345 -> '2.3 s', 75 -> '75 s'."""
    v = float(v or 0)
    if v < 1:
        return f"{round(v * 1000)} ms"
    return f"{v:.1f} s" if v < 10 else f"{round(v)} s"


def _cfg_rc(run_id: int):
    rc = run_cache.get(run_id)
    return config_loader.get(rc.config_key), rc


# ============================================================================
# Outer graph nodes
# ============================================================================

def start_run(state: RunState) -> Dict[str, Any]:
    t_start = time.time()
    run_id = state.get("run_id") or writer.next_run_id()
    user = state.get("started_by") or settings.DEFAULT_USER
    trig = state.get("trigger_type") or "RUN_NOW"
    writer.insert_run({
        "RUN_ID": run_id, "LEDGER_ID": int(state["ledger_id"]), "PERIOD_NAME": state["period_name"],
        "TRIGGER_TYPE": trig, "STARTED_BY": user, "STARTED_AT": writer.now(), "STATUS": "RUNNING",
    }, writer.audit_row("RUN_START", "RUN", run_id, None, None,
                        {"run_id": run_id, "ledger_id": state["ledger_id"], "period": state["period_name"],
                         "trigger": trig, "check_codes": state.get("check_codes")}, user))
    rc = run_cache.create(run_id, ledger_id=int(state["ledger_id"]), period_name=state["period_name"],
                          started_by=user, trigger_type=trig)
    rc.t0 = t_start
    rc.stage("setup", "active", note="Creating the run and reading the setup")
    rc.add_time("start_run", (time.time() - t_start) * 1000)
    events.emit(run_id, "start_run", f"Run {run_id} started for ledger {state['ledger_id']} {state['period_name']}")
    return {"run_id": run_id}


@timed("load_config")
def load_config(state: RunState) -> Dict[str, Any]:
    run_id = state["run_id"]
    rc = run_cache.get(run_id)
    t0 = time.time()
    try:
        cfg, key, hit = config_loader.load()
        rc.config_key = key
        rc.base_binds = periods.run_binds(rc.ledger_id, rc.period_name, cfg.pi("DEFAULT_WINDOW_DAYS"))
        gl_period = rc.base_binds["p_period"]            # GL spelling, e.g. Oct-10 on Vision
        fix_period = gl_period != rc.period_name
        rc.period_name = gl_period
        rc.check_codes, rc.skipped_checks = cfg.runnable_checks(rc.ledger_id, state.get("check_codes"))
        rc.history = history.load(run_id, rc.ledger_id, rc.period_name, rc.base_binds.get("p_prior_period"),
                                  rc.check_codes)
        rc.ai_sem = threading.Semaphore(max(1, cfg.pi("PARALLEL_AI_CALLS")))
        snap = cfg.snapshot(rc.check_codes)
        snap.update(skipped_checks=rc.skipped_checks, config_from_cache=hit,
                    period={k: str(v) for k, v in rc.base_binds.items() if k.startswith("p_")},
                    last_run_of_check=rc.history.last_run_of_check, prior_period_run=rc.history.prior_run_id)
        rc.snapshot = snap
        writer.update_run(run_id, {"CONFIG_SNAPSHOT_JSON": writer.jdump(snap),
                                   **({"PERIOD_NAME": gl_period} if fix_period else {})})
        events.emit(run_id, "load_config",
                    f"{len(rc.check_codes)} active checks to run"
                    + (f", {len(rc.skipped_checks)} skipped" if rc.skipped_checks else "")
                    + f" · config {'from cache' if hit else 'loaded'} in {time.time() - t0:.2f}s",
                    checks=rc.check_codes, skipped=rc.skipped_checks)
        rc.marks["config_done"] = time.time()
        rc.stage("setup", "done", note=f"{len(rc.check_codes)} checks ready")
        rc.stage("checks", "active", total=len(rc.check_codes), exceptions=0,
                 note=f"Running {len(rc.check_codes)} checks on EBS")
        return {"config_key": key}
    except (config_loader.ConfigError, periods.PeriodError, db.DBError) as e:
        rc.snapshot = {"error": str(e)}
        events.emit(run_id, "load_config", f"Cannot start: {e}", level="error")
        rc.stage("setup", "error", error=str(e)[:300], note="Could not load the setup")
        return {"config_key": None, "errors": [f"load_config: {e}"]}


def fan_out_checks(state: RunState):
    if not state.get("config_key"):
        return "finish_run"
    rc = run_cache.get(state["run_id"])
    if not rc.check_codes:
        return "finish_run"
    return [Send("run_check", {"run_id": state["run_id"], "check_code": c, "config_key": state["config_key"]})
            for c in rc.check_codes]


@timed("run_check")
def run_check(payload: Dict[str, Any]) -> Dict[str, Any]:
    run_id, code = payload["run_id"], payload["check_code"]
    cfg, rc = _cfg_rc(run_id)
    check = cfg.checks[code]
    t0 = time.time()
    res = {"check_code": code, "rows": 0, "new": 0, "open": 0, "cleared": 0, "skipped_unchanged": 0,
           "investigate": [], "ms": 0, "error": None}
    try:
        rows, stats = check_exec.run_query(rc, cfg, check)
        out, inv, skip_pairs, cleared = check_exec.compare(rc, cfg, check, rows)
        rc.expect(code, len(inv))
        b = rc.buffer(code).take()
        b.extend("RAC_GL_AUDIT_EXCEPTIONS", out + cleared)
        with writer.transaction() as tx:                   # one commit per check
            b.write(tx)
            writer.copy_children(tx, skip_pairs, run_id)
        rc.bump("skipped_unchanged", len(skip_pairs))
        with rc.lock:
            rc.reused_from.update({new: old for old, new in skip_pairs})
        res.update(rows=len(out), new=sum(1 for e in out if e["RUN_STATE"] == "NEW"),
                   open=sum(1 for e in out if e["RUN_STATE"] == "OPEN"), cleared=len(cleared),
                   skipped_unchanged=len(skip_pairs), investigate=inv, fetched=stats["fetched"],
                   dropped_by_tolerance=stats["dropped_by_tolerance"],
                   dropped_reversal=stats.get("dropped_reversal", 0), truncated=stats["truncated"])
        res["ms"] = int((time.time() - t0) * 1000)
        rc.check_stats[code] = res
        rc.tick("checks", exceptions=len(out))
        events.emit(run_id, "run_check",
                    f"{code} {check['name']}: {len(out)} exceptions ({res['new']} new, {res['open']} open, "
                    f"{len(cleared)} cleared, {len(skip_pairs)} unchanged) in {res['ms']} ms",
                    check_code=code, **{k: res[k] for k in ("rows", "new", "open", "cleared", "skipped_unchanged")})
        return {"check_results": [res]}
    except Exception as e:  # noqa: BLE001  (one check never blocks the rest)
        msg = str(e) if isinstance(e, (check_exec.CheckError, db.DBError)) else f"{type(e).__name__}: {e}"
        if not isinstance(e, (check_exec.CheckError, db.DBError)):
            logger.error("run_check %s failed\n%s", code, traceback.format_exc())
        res.update(error=msg, ms=int((time.time() - t0) * 1000))
        rc.check_stats[code] = res
        try:
            b = rc.buffer(code).take()
            b.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row("CHECK_FAILED", "CHECK", f"{run_id}:{code}", None, None,
                                                             {"run_id": run_id, "error": msg[:2000]}, rc.started_by))
            b.flush()
        except Exception:  # noqa: BLE001
            logger.exception("could not log the failed check %s", code)
        rc.tick("checks", failed=1, error=f"{code}: {msg[:200]}")
        events.emit(run_id, "run_check", f"{code} failed: {msg}", check_code=code, level="error")
        return {"check_results": [res], "errors": [f"{code}: {msg}"]}


def checks_done(state: RunState) -> Dict[str, Any]:
    """Join: runs once, after every run_check branch."""
    rc = run_cache.get(state["run_id"])
    rc.marks["checks_done"] = time.time()
    rc.marks.setdefault("config_done", rc.marks["checks_done"])
    res = state.get("check_results") or []
    n_inv = sum(len(r.get("investigate") or []) for r in res)
    n_found = sum(r["rows"] for r in res)
    n_same = sum(r["skipped_unchanged"] for r in res)
    n_fail = sum(1 for r in res if r.get("error"))
    rc.stage("checks", "done", exceptions=n_found,
             note=f"Found {n_found} exceptions in {len(res)} checks"
                  + (f" · {n_same} unchanged, answers reused" if n_same else "")
                  + (f" · {n_fail} checks failed" if n_fail else ""))
    for k, label in (("evidence", "Fetching the journal lines and balances"), ("signals", "Working out the clues"),
                     ("ai", "The AI explains each exception"), ("verify", "Checking the AI's numbers")):
        if n_inv:
            rc.stage(k, None, total=n_inv, note=label)
        else:
            rc.stage(k, "skipped", total=0, note="Nothing new to investigate")
    events.emit(state["run_id"], "checks_done",
                f"{len(res)} checks done · {sum(r['rows'] for r in res)} exceptions · "
                f"{n_inv} to investigate · {sum(r['skipped_unchanged'] for r in res)} unchanged since the last run",
                to_investigate=n_inv)
    if len(rc.run_log):
        rc.run_log.take().flush()
    return {}


def fan_out_exceptions(state: RunState):
    cfg, rc = _cfg_rc(state["run_id"])
    sends = []
    # AI_MAX_EXCEPTIONS: only the N largest exceptions (by amount) go to the AI; the rest get the
    # rules answer (no AI call, instant). 0 = no limit.
    eids = [eid for r in state.get("check_results") or [] for eid in r.get("investigate") or []]
    cap = cfg.pi("AI_MAX_EXCEPTIONS")
    rc.rules_only = set()
    if cap > 0 and len(eids) > cap:
        ranked = sorted(eids, key=lambda e: abs(float(rc.exceptions[e].get("amount") or 0)), reverse=True)
        rc.rules_only = set(ranked[cap:])
        events.emit(state["run_id"], "ai_cap",
                    f"AI_MAX_EXCEPTIONS={cap}: the {cap} largest go to the AI, "
                    f"{len(rc.rules_only)} get the rules answer")
    for r in state.get("check_results") or []:
        for eid in r.get("investigate") or []:
            info = rc.exceptions[eid]
            sends.append(Send("exception", {
                "run_id": state["run_id"], "exception_id": eid, "check_code": info["check_code"],
                "shape_code": info["shape"], "evidence_ref": str(eid), "signals": [], "answer": None,
                "attempt_no": 0, "failed_claims": [], "error": None}))
    return sends or "finish_run"


# ============================================================================
# Exception subgraph nodes
# ============================================================================

@timed("gather_evidence")
def gather_evidence(s: ExceptionState) -> Dict[str, Any]:
    cfg, rc = _cfg_rc(s["run_id"])
    rc.stage("evidence", "active")
    try:
        evidence.gather(rc, cfg, s["exception_id"])
        rc.tick("evidence")
        return {"evidence_ref": str(s["exception_id"])}
    except Exception as e:  # noqa: BLE001
        logger.error("gather_evidence %s\n%s", s["exception_id"], traceback.format_exc())
        rc.tick("evidence", failed=1, error=str(e)[:300])
        return {"error": f"gather_evidence: {e}"}


@timed("compute_signals")
def compute_signals(s: ExceptionState) -> Dict[str, Any]:
    cfg, rc = _cfg_rc(s["run_id"])
    if s.get("error"):
        rc.tick("signals", failed=1)
        return {}
    eid = s["exception_id"]
    try:
        info = rc.exceptions[eid]
        check = cfg.checks[info["check_code"]]
        ctx = signals.Ctx(info, rc.evidence.get(eid, {}), evidence.exception_binds(rc, check, info), rc.history, check)
        res = signals.compute(ctx, cfg.shape_signals.get(info["shape"], []), cfg.signals,
                              (check.get("settings") or {}).get("signal_params") or {}, cfg.signal_evidence)
        rc.signal_detail[eid] = res
        rc.buffer(info["check_code"]).extend("RAC_GL_AUDIT_SIGNAL_RESULTS", [{
            "EXCEPTION_ID": eid, "SIGNAL_CODE": r["code"], "RESULT_VALUE": r["value"], "RESULT_AMOUNT": r["amount"],
            "REF_TEXT": r.get("ref"), "DETAIL_JSON": writer.jdump(r.get("detail")),
        } for r in res])
        rc.tick("signals")
        return {"signals": [{"code": r["code"], "value": r["value"], "amount": r["amount"], "ref": r.get("ref")}
                            for r in res]}
    except Exception as e:  # noqa: BLE001
        logger.error("compute_signals %s\n%s", eid, traceback.format_exc())
        rc.tick("signals", failed=1, error=str(e)[:300])
        return {"error": f"compute_signals: {e}"}


@timed("investigate")
def investigate_node(s: ExceptionState) -> Dict[str, Any]:
    attempt = int(s.get("attempt_no") or 0) + 1
    cfg, rc = _cfg_rc(s["run_id"])
    if s.get("error"):
        if attempt == 1:
            rc.tick("ai", failed=1)
        return {"attempt_no": attempt}
    eid = s["exception_id"]
    rc.stage("ai", "active")
    try:
        ans = investigator.investigate(rc, cfg, eid, rc.signal_detail.get(eid, []), attempt, s.get("failed_claims"))
        by_ai = bool(ans.get("tokens_in") or ans.get("tokens_out"))
        if by_ai:
            with rc.lock:
                rc.ai_streak, rc.ai_ok_n = 0, rc.ai_ok_n + 1
        stats = {k: int(ans.get(k) or 0) for k in ("ai_ms", "ai_calls", "busy_retries")}
        if attempt == 1:
            rc.tick("ai", **({"ai_answers": 1} if by_ai else {"rules_answers": 1}), **stats)
        else:
            rc.tick("ai", n=0, retries=1, **stats)
        return {"answer": ans, "attempt_no": attempt}
    except Exception as e:  # noqa: BLE001  the AI call failed: say why, and still give a rules answer
        msg = f"{type(e).__name__}: {e}"[:600]
        logger.error("investigate %s\n%s", eid, traceback.format_exc())
        stop_after = max(1, cfg.pi("AI_FAILS_BEFORE_STOP"))
        with rc.lock:
            rc.ai_streak += 1
            rc.ai_fail_n += 1
            rc.ai_first_error = rc.ai_first_error or msg
            first_errors = rc.ai_fail_n <= 3
            stop_now = rc.ai_down is None and rc.ai_streak >= stop_after
            if stop_now:
                rc.ai_down = msg
        info = rc.exceptions[eid]
        if first_errors:
            events.emit(s["run_id"], "ai_error", f"AI call failed for {info['check_code']} {info['key']}: {msg}",
                        level="error")
        if stop_now:
            events.emit(s["run_id"], "ai_error", f"AI failed {stop_after} times in a row - the remaining exceptions get "
                        f"the rules answer. Reason: {msg}", level="error")
        rc.tick("ai", n=1 if attempt == 1 else 0, failed=1, error=msg)
        ans = investigator.rules_answer(cfg, cfg.checks[info["check_code"]], info, rc.signal_detail.get(eid, []))
        ans["explanation"] = f"AI not available ({msg[:200]}). Rules answer: {ans.get('explanation') or ''}"
        ans.update(model=model_name_safe(), trace_id=None, tokens_in=0, tokens_out=0, needs_investigation=True)
        return {"answer": ans, "attempt_no": attempt}


def model_name_safe() -> str:
    try:
        from gl_check_runner_agent import model as _m
        return _m.model_name()
    except Exception:  # noqa: BLE001
        return "none"


@timed("verify_claims")
def verify_claims(s: ExceptionState) -> Dict[str, Any]:
    cfg, rc = _cfg_rc(s["run_id"])
    eid = s["exception_id"]
    info = rc.exceptions[eid]
    check = cfg.checks[info["check_code"]]
    attempt = int(s.get("attempt_no") or 1)
    ans = s.get("answer") or {}
    buf = rc.buffer(info["check_code"])
    if s.get("error") and not ans:
        ans = {"causes": [], "fixes": [], "claims": [], "needs_investigation": True,
               "explanation": f"Not investigated: {s['error']}", "model": None}
    checked, failed = claims.verify(ans, rc.evidence.get(eid, {}), info["row"], rc.signal_detail.get(eid, []),
                                    cfg.causes, check.get("allowed_fixes_list") or [], cfg.pf("CLAIM_AMOUNT_TOLERANCE"))
    if not ans.get("claims") and not ans.get("error") and not s.get("error"):
        failed = failed + [{"kind": "NONE", "source": "-", "why": "the answer has no claims to check", "passed": False}]
    retries = cfg.pi("CLAIM_RETRIES")
    can_retry = bool(failed) and attempt <= retries and not s.get("error") and not ans.get("error")
    final = not can_retry
    passed = not failed
    needs = bool(ans.get("needs_investigation")) or (final and not passed) or bool(s.get("error")) or bool(ans.get("error"))
    if failed:
        rc.bump("claims_failed")
    buf.add("RAC_GL_AUDIT_AI_ANSWERS", {
        "EXCEPTION_ID": eid, "RUN_ID": s["run_id"], "ATTEMPT_NO": attempt,
        "MODEL": ans.get("model") or "none", "PROMPT_VERSION": settings.PROMPT_VERSION,
        "CAUSES_JSON": writer.jdump(ans.get("causes") or []), "FIXES_JSON": writer.jdump(ans.get("fixes") or []),
        "EXPLANATION": ans.get("explanation"), "CLAIMS_JSON": writer.jdump(checked),
        "CLAIMS_PASSED": "Y" if passed else "N", "CLAIMS_FAILED_JSON": writer.jdump(failed) if failed else None,
        "NEEDS_INVESTIGATION": "Y" if needs else "N", "TRACE_ID": ans.get("trace_id"),
        "TOKENS_IN": ans.get("tokens_in"), "TOKENS_OUT": ans.get("tokens_out"),
    })
    buf.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
        "AI_ANSWER", "EXCEPTION", eid, None, None,
        {"run_id": s["run_id"], "attempt": attempt, "claims_passed": passed, "failed": len(failed),
         "retry": can_retry, "causes": [c.get("cause_code") for c in ans.get("causes") or []],
         "fixes": [f.get("fix_code") for f in ans.get("fixes") or []], "extra_queries": len(ans.get("extra_queries") or []),
         "model": ans.get("model"), "trace_id": ans.get("trace_id"), "error": s.get("error") or ans.get("error")},
        rc.started_by))
    out: Dict[str, Any] = {"failed_claims": failed if can_retry else []}
    if final:
        rc.tick("verify", failed=0 if passed else 1)
        if s.get("error"):
            rc.bump("exception_errors")
        batch = rc.exception_done(info["check_code"])
        if batch is not None and len(batch):
            try:
                batch.flush()                        # last exception of the check: one commit
            except Exception as e:  # noqa: BLE001
                logger.error("flush for %s failed\n%s", info["check_code"], traceback.format_exc())
                out["exception_results"] = [{"exception_id": eid, "error": f"save failed: {e}"}]
                return out
        events.emit(s["run_id"], "verify_claims",
                    f"{info['check_code']} {info['key']}: "
                    + ", ".join(c.get("cause_code", "?") for c in ans.get("causes") or []) +
                    f" · claims {'passed' if passed else 'FAILED'} (attempt {attempt})"
                    + (" · needs investigation" if needs else ""), exception_id=eid)
        out["exception_results"] = [{
            "exception_id": eid, "check_code": info["check_code"], "attempt_no": attempt, "claims_passed": passed,
            "needs_investigation": needs, "error": s.get("error") or ans.get("error"),
            "causes": [c.get("cause_code") for c in ans.get("causes") or []]}]
    else:
        events.emit(s["run_id"], "verify_claims", f"{info['check_code']} {info['key']}: {len(failed)} claim(s) failed,"
                    f" back to the Investigator once", exception_id=eid)
    return out


def retry_or_end(s: ExceptionState) -> str:
    return "retry" if s.get("failed_claims") else "end"


# ============================================================================
# finish
# ============================================================================

def finish_run(state: RunState) -> Dict[str, Any]:
    t_fin = time.time()
    run_id = state["run_id"]
    rc = run_cache.get(run_id)
    rc.stage("save", "active", note="Saving the results")
    rc.marks.setdefault("config_done", t_fin)
    rc.marks.setdefault("checks_done", t_fin)
    errors = list(state.get("errors") or [])
    for b in rc.remaining_buffers():
        try:
            b.flush()
        except Exception as e:  # noqa: BLE001
            errors.append(f"save: {e}")
    results = state.get("check_results") or []
    ex_results = state.get("exception_results") or []
    failed = [r for r in results if r.get("error")]
    ex_err = [r for r in ex_results if r.get("error")]
    for r in ex_err:
        errors.append(f"exception {r['exception_id']}: {r['error']}")
    if rc.ai_fail_n:
        errors.append(f"AI failed for {rc.ai_fail_n} exception(s), rules answers used: {rc.ai_first_error}")
    found = sum(r["rows"] for r in results)
    if not state.get("config_key") or (results and len(failed) == len(results)):
        status = "FAILED"
    elif errors:
        status = "PARTIAL"
    else:
        status = "COMPLETE"
    snap = dict(getattr(rc, "snapshot", {}) or {})
    snap.update(checks_ok=[r["check_code"] for r in results if not r.get("error")],
                checks_failed={r["check_code"]: r["error"] for r in failed},
                counts={"exceptions": found, "new": sum(r["new"] for r in results),
                        "open": sum(r["open"] for r in results), "cleared": sum(r["cleared"] for r in results),
                        "skipped_unchanged": sum(r["skipped_unchanged"] for r in results),
                        "investigated": len(ex_results),
                        "needs_investigation": sum(1 for r in ex_results if r.get("needs_investigation")),
                        "claims_passed": sum(1 for r in ex_results if r.get("claims_passed"))},
                counters=rc.counters, seconds=round(time.time() - rc.t0, 2),
                reused_from={str(k): v for k, v in rc.reused_from.items()},
                check_ms={r["check_code"]: r["ms"] for r in results})
    rc.add_time("finish_run", (time.time() - t_fin) * 1000)
    with rc.plock:
        for k, v in rc.prog.items():
            if v["state"] in ("pending", "active"):
                v["state"] = "skipped" if not v.get("total") and not v.get("done") else "done"
                v["t_end"] = v["t_end"] or time.time()
                v["t_start"] = v["t_start"] or v["t_end"]
    rc.stage("save", "done", note=f"Run {status.lower()} · saved to the RAC_GL_AUDIT tables",
             status=status, exceptions=found, error="; ".join(errors)[:500] if errors else None)
    snap["timings"] = rc.timings(time.time())
    snap["seconds"] = snap["timings"][-1]["time_s"]
    snap["progress"] = rc.progress()
    end = writer.Batch()
    end.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
        "RUN_END", "RUN", run_id, None, found,
        {"run_id": run_id, "status": status, "checks_run": len(results), "checks_failed": len(failed),
         "seconds": snap["seconds"], **snap["counts"], **rc.counters}, rc.started_by))
    writer.update_run(run_id, {
        "ENDED_AT": writer.now(), "STATUS": status, "CHECKS_RUN": len(results), "EXCEPTIONS_FOUND": found,
        "CONFIG_SNAPSHOT_JSON": writer.jdump(snap), "ERROR_TEXT": "; ".join(errors)[:4000] if errors else None,
    }, end)
    for t in snap["timings"]:
        events.emit(run_id, "timing", f"{t['step']:>5}  {t['name']:<22} {_secs(t['time_s']):>10}  "
                    f"work {_secs(t.get('work_s', t['time_s'])):>10}   {t['about']}")
    events.emit(run_id, "finish_run", f"Run {run_id} {status}: {len(results)} checks, {found} exceptions, "
                f"{len(ex_results)} investigated in {snap['seconds']}s", status=status, done=True,
                timings=snap["timings"])
    run_cache.drop(run_id)
    return {}


# ============================================================================
# Build
# ============================================================================

def build_exception_graph():
    x = StateGraph(ExceptionState, output_schema=ExceptionOutput)
    x.add_node("gather_evidence", gather_evidence)
    x.add_node("compute_signals", compute_signals)
    x.add_node("investigate", investigate_node)        # the only LLM node
    x.add_node("verify_claims", verify_claims)
    x.add_edge(START, "gather_evidence")
    x.add_edge("gather_evidence", "compute_signals")
    x.add_edge("compute_signals", "investigate")
    x.add_edge("investigate", "verify_claims")
    x.add_conditional_edges("verify_claims", retry_or_end, {"retry": "investigate", "end": END})
    return x.compile()


def build_graph(checkpointer=None):
    exception_graph = build_exception_graph()
    g = StateGraph(RunState)
    g.add_node("start_run", start_run)
    g.add_node("load_config", load_config)
    g.add_node("run_check", run_check)                 # receives Send("run_check", {...})
    g.add_node("checks_done", checks_done)             # join: waits for every run_check branch
    g.add_node("exception", exception_graph)           # compiled subgraph
    g.add_node("finish_run", finish_run)
    g.add_edge(START, "start_run")
    g.add_edge("start_run", "load_config")
    g.add_conditional_edges("load_config", fan_out_checks, ["run_check", "finish_run"])
    g.add_edge("run_check", "checks_done")
    g.add_conditional_edges("checks_done", fan_out_exceptions, ["exception", "finish_run"])
    g.add_edge("exception", "finish_run")
    g.add_edge("finish_run", END)
    return g.compile(checkpointer=checkpointer)


_graph = None
_graph_lock = threading.Lock()


def graph():
    global _graph
    with _graph_lock:
        if _graph is None:
            cp = None
            if settings.CHECKPOINTER == "memory":
                from langgraph.checkpoint.memory import InMemorySaver
                cp = InMemorySaver()
            _graph = build_graph(cp)
        return _graph


def _param_int(key: str) -> int:
    try:
        rows = db.ro_rows(f"SELECT PARAM_VALUE FROM {db.T('RAC_GL_AUDIT_PARAMETERS')} WHERE PARAM_KEY = :k", {"k": key})
        return max(1, int(float(rows[0]["param_value"]))) if rows else int(settings.PARAM_DEFAULTS[key])
    except Exception:  # noqa: BLE001
        return int(settings.PARAM_DEFAULTS[key])


def _parallel_checks() -> int:
    return _param_int("PARALLEL_CHECKS")


def _max_concurrency() -> int:
    """LangGraph's max_concurrency caps every fanned-out task: checks AND exceptions. An exception holds its slot
    from evidence to verify, including the wait for the AI. So allow PARALLEL_EXCEPTIONS exceptions at once
    (default 60): evidence and signals for the next exceptions are ready while the AI is busy, and the AI is
    still limited to PARALLEL_AI_CALLS by its own semaphore, the database by the connection pool."""
    return max(_param_int("PARALLEL_CHECKS"), _param_int("PARALLEL_AI_CALLS"), _param_int("PARALLEL_EXCEPTIONS"))


def run_checks(ledger_id: int, period_name: str, trigger_type: str = "RUN_NOW", started_by: Optional[str] = None,
               check_codes: Optional[List[str]] = None, run_id: Optional[int] = None) -> Dict[str, Any]:
    """Run the graph to the end -> the RUNS row (and counts). Called by the assistant, scheduler, API and CLI."""
    state: RunState = {"ledger_id": int(ledger_id), "period_name": period_name.strip().upper(),
                       "trigger_type": trigger_type, "started_by": started_by or settings.DEFAULT_USER,
                       "check_codes": check_codes or None, "check_results": [], "exception_results": [], "errors": []}
    if run_id:
        state["run_id"] = int(run_id)
    cfg: Dict[str, Any] = {"max_concurrency": _max_concurrency(), "recursion_limit": 50}
    if settings.CHECKPOINTER == "memory":
        cfg["configurable"] = {"thread_id": f"run-{run_id or time.time()}"}
    cfg.setdefault("configurable", {}).update(ledger_id=int(ledger_id), period_name=state["period_name"],
                                              user=state["started_by"])
    out = graph().invoke(state, cfg)
    return run_summary(out["run_id"])


def run_summary(run_id: int) -> Dict[str, Any]:
    rows = db.ro_rows(f"SELECT run_id, ledger_id, period_name, trigger_type, started_by, started_at, ended_at, status, "
                      f"checks_run, exceptions_found, config_snapshot_json, error_text FROM {db.T('RAC_GL_AUDIT_RUNS')} "
                      f"WHERE run_id = :run_id", {"run_id": int(run_id)}, 1)
    if not rows:
        return {"run_id": run_id, "status": "UNKNOWN"}
    r = rows[0]
    try:
        snap = json.loads(r.pop("config_snapshot_json") or "{}")
    except ValueError:
        snap = {}
    r["counts"] = snap.get("counts", {})
    r["counters"] = snap.get("counters", {})
    r["seconds"] = snap.get("seconds")
    r["timings"] = snap.get("timings", [])
    r["checks_failed"] = snap.get("checks_failed", {})
    r["skipped_checks"] = snap.get("skipped_checks", {})
    r["sql_statuses_allowed"] = snap.get("sql_statuses_allowed")
    return r


def start_background(ledger_id: int, period_name: str, trigger_type: str, started_by: str,
                     check_codes: Optional[List[str]]) -> int:
    """For the app: allocate RUN_ID now, run the graph in a thread, return at once."""
    run_id = writer.next_run_id()

    def go():
        try:
            run_checks(ledger_id, period_name, trigger_type, started_by, check_codes, run_id)
        except Exception as e:  # noqa: BLE001
            logger.error("run %s crashed\n%s", run_id, traceback.format_exc())
            try:
                writer.update_run(run_id, {"STATUS": "FAILED", "ENDED_AT": writer.now(), "ERROR_TEXT": str(e)[:4000]})
            except Exception:  # noqa: BLE001
                pass
            events.emit(run_id, "finish_run", f"Run {run_id} FAILED: {e}", status="FAILED", done=True, level="error")
            run_cache.drop(run_id)

    threading.Thread(target=go, name=f"run-{run_id}", daemon=True).start()
    return run_id
