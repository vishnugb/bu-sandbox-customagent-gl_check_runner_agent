"""
Run-scoped memory. The LangGraph state carries IDs and short results only; rows live here.

  * exceptions[EXCEPTION_ID]   the check row, key, rule, binds  (graph state has only the ID)
  * evidence[EXCEPTION_ID]     the full evidence package (all fetched rows). investigate and
                               verify_claims read the same package; the claims check never queries.
  * evidence query cache       several exceptions often need the same evidence (same code, variant
                               and binds) -> run once per run
  * write buffers              evidence / signal results / AI answers / audit log, written in bulk
                               with ONE commit when the last exception of a check is done
"""

from __future__ import annotations

import threading
import time
from dataclasses import dataclass, field
from typing import Any, Callable, Dict, List, Optional, Tuple

from gl_check_runner_agent.tools import writer


@dataclass
class RunCache:
    run_id: int
    ledger_id: int
    period_name: str
    started_by: str
    trigger_type: str
    t0: float = field(default_factory=time.time)
    config_key: Optional[str] = None
    base_binds: Dict[str, Any] = field(default_factory=dict)
    check_codes: List[str] = field(default_factory=list)
    skipped_checks: Dict[str, str] = field(default_factory=dict)
    history: Any = None
    snapshot: Dict[str, Any] = field(default_factory=dict)
    reused_from: Dict[int, int] = field(default_factory=dict)   # new EXCEPTION_ID -> earlier one (step 5)
    node_ms: Dict[str, List[float]] = field(default_factory=dict) # node -> [calls, total ms]
    marks: Dict[str, float] = field(default_factory=dict)         # wall-clock marks: config_done, checks_done
    exceptions: Dict[int, Dict[str, Any]] = field(default_factory=dict)
    evidence: Dict[int, Dict[str, Dict[str, Any]]] = field(default_factory=dict)
    signal_detail: Dict[int, List[Dict[str, Any]]] = field(default_factory=dict)
    check_stats: Dict[str, Dict[str, Any]] = field(default_factory=dict)
    ai_sem: threading.Semaphore = field(default_factory=lambda: threading.Semaphore(5))
    lock: threading.Lock = field(default_factory=threading.Lock)
    _ev_cache: Dict[Tuple, Any] = field(default_factory=dict)
    _ev_wait: Dict[Tuple, threading.Event] = field(default_factory=dict)
    _pending: Dict[str, int] = field(default_factory=dict)
    _buffers: Dict[str, writer.Batch] = field(default_factory=dict)
    run_log: writer.Batch = field(default_factory=writer.Batch)
    counters: Dict[str, int] = field(default_factory=lambda: {
        "queries": 0, "evidence_cache_hits": 0, "ai_calls": 0, "tokens_in": 0, "tokens_out": 0,
        "guard_rejects": 0, "skipped_unchanged": 0, "claims_failed": 0, "exception_errors": 0})

    # ── live progress for the UI (one entry per step of the vertical flow) ──────────────────
    ai_down: Optional[str] = None        # set when the AI keeps failing: the rest get rules answers
    ai_streak: int = 0                    # AI failures in a row
    ai_ok_n: int = 0
    ai_fail_n: int = 0
    ai_first_error: Optional[str] = None
    prog: Dict[str, Dict[str, Any]] = field(default_factory=dict)
    plock: threading.Lock = field(default_factory=threading.Lock)

    def stage(self, key: str, state: Optional[str] = None, **kw):
        """Start / update / finish a step: state active|done|error|skipped, total, note, error."""
        now = time.time()
        with self.plock:
            s = self.prog.setdefault(key, {"state": "pending", "done": 0, "failed": 0, "total": None,
                                           "t_start": None, "t_end": None, "note": "", "error": None})
            if state and state != "pending" and s["t_start"] is None:
                s["t_start"] = now
            if state in ("done", "error", "skipped") and s["t_end"] is None:
                s["t_end"] = now
            if state:
                s["state"] = state
            s.update(kw)

    def tick(self, key: str, n: int = 1, failed: int = 0, **extra):
        """One more item done in a step; the step finishes when done reaches total."""
        now = time.time()
        with self.plock:
            s = self.prog.setdefault(key, {"state": "pending", "done": 0, "failed": 0, "total": None,
                                           "t_start": None, "t_end": None, "note": "", "error": None})
            if s["t_start"] is None:
                s["t_start"] = now
            if s["state"] == "pending":
                s["state"] = "active"
            s["done"] += n
            s["failed"] += failed
            for k, v in extra.items():
                s[k] = s.get(k, 0) + v if isinstance(v, int) else v
            if s["total"] is not None and s["done"] >= s["total"] and s["state"] == "active":
                s["state"], s["t_end"] = "done", now

    def progress(self) -> Dict[str, Any]:
        now = time.time()
        with self.plock:
            st = {k: {**v, "seconds": round(((v["t_end"] or now) - v["t_start"]), 2) if v["t_start"] else None}
                  for k, v in self.prog.items()}
        for v in st.values():
            v.pop("t_start", None), v.pop("t_end", None)
        return {"run_id": self.run_id, "elapsed": round(now - self.t0, 2), "stages": st}

    def add_time(self, node: str, ms: float):
        with self.lock:
            v = self.node_ms.setdefault(node, [0, 0.0])
            v[0] += 1
            v[1] += ms

    def timings(self, end: float) -> List[Dict[str, Any]]:
        """The 6 main steps with a short description and the time each took. Steps 3-6 run for all
        exceptions at the same time, so their shared clock time is split by how much work each step did;
        the 6 times add up to the total."""
        n = lambda k: self.node_ms.get(k, [0, 0.0])[1] / 1000.0
        cfg = self.marks.get("config_done", end)
        chk = self.marks.get("checks_done", end)
        par = max(0.0, end - chk)
        work = {"3": n("gather_evidence"), "4": n("compute_signals"), "5": n("investigate"),
                "6": n("verify_claims") + n("finish_run")}
        tot_work = sum(work.values()) or 1.0
        steps = [
            ("1", "Start and load setup", "Creates the run and reads the checks, SQL and settings", cfg - self.t0),
            ("2", "Run the checks", "Runs each check's SQL on EBS and saves the exceptions found", chk - cfg),
            ("3", "Gather evidence", "Fetches the journal lines and balances behind each exception",
             par * work["3"] / tot_work),
            ("4", "Work out signals", "Finds simple clues in the evidence (manual, late, reversing ...)",
             par * work["4"] / tot_work),
            ("5", "AI investigation", "The AI explains the likely cause and fix of each exception",
             par * work["5"] / tot_work),
            ("6", "Check and save", "Checks the AI's numbers against the evidence and saves everything",
             par * work["6"] / tot_work),
        ]
        # work_s = the real time the step took, added up over every exception (steps 1-2: same as time_s)
        work_s = {"1": cfg - self.t0, "2": chk - cfg, **work}
        out = [{"step": s, "name": nm, "about": ab, "time_s": round(max(0.0, t), 3),
                "work_s": round(max(0.0, work_s[s]), 3)} for s, nm, ab, t in steps]
        out.append({"step": "total", "name": "Total", "about": "Start to finish", "time_s": round(end - self.t0, 3),
                    "work_s": round(end - self.t0, 3)})
        return out

    def bump(self, key: str, n: int = 1):
        with self.lock:
            self.counters[key] = self.counters.get(key, 0) + n

    # ── evidence query cache (one execution per code/variant/binds per run) ──
    def cached_query(self, key: Tuple, fn: Callable[[], Any]) -> Tuple[Any, bool]:
        with self.lock:
            if key in self._ev_cache:
                self.counters["evidence_cache_hits"] += 1
                return self._ev_cache[key], True
            ev = self._ev_wait.get(key)
            owner = ev is None
            if owner:
                ev = self._ev_wait[key] = threading.Event()
        if not owner:
            ev.wait(timeout=600)
            with self.lock:
                if key in self._ev_cache:
                    self.counters["evidence_cache_hits"] += 1
                    return self._ev_cache[key], True
            return fn(), False                      # owner failed: run it ourselves
        try:
            val = fn()
            with self.lock:
                self._ev_cache[key] = val
            return val, False
        finally:
            ev.set()
            with self.lock:
                self._ev_wait.pop(key, None)

    # ── write buffers ────────────────────────────────────────────────────────
    def buffer(self, check_code: str) -> writer.Batch:
        with self.lock:
            b = self._buffers.get(check_code)
            if b is None:
                b = self._buffers[check_code] = writer.Batch()
            return b

    def expect(self, check_code: str, n: int):
        with self.lock:
            self._pending[check_code] = self._pending.get(check_code, 0) + n

    def exception_done(self, check_code: str) -> Optional[writer.Batch]:
        """Called when an exception subgraph ends. Returns the check's batch when it was the last one."""
        with self.lock:
            self._pending[check_code] = self._pending.get(check_code, 1) - 1
            if self._pending[check_code] > 0:
                return None
            b = self._buffers.pop(check_code, None)
        return b

    def remaining_buffers(self) -> List[writer.Batch]:
        with self.lock:
            out = [b for b in self._buffers.values() if len(b)]
            self._buffers = {}
        return out


_runs: Dict[int, RunCache] = {}
_lock = threading.Lock()


def create(run_id: int, **kw) -> RunCache:
    rc = RunCache(run_id=run_id, **kw)
    with _lock:
        _runs[run_id] = rc
    return rc


def get(run_id: int) -> RunCache:
    with _lock:
        rc = _runs.get(run_id)
    if rc is None:
        raise KeyError(f"Run {run_id} has no run cache (finished or started in another process)")
    return rc


_final: Dict[int, Dict[str, Any]] = {}          # last progress of finished runs (for the UI)


def drop(run_id: int):
    with _lock:
        rc = _runs.pop(run_id, None)
        if rc is not None:
            _final[run_id] = rc.progress()
            for k in sorted(_final)[:-50]:
                _final.pop(k, None)


def final_progress(run_id: int) -> Optional[Dict[str, Any]]:
    with _lock:
        return _final.get(run_id)


def active_runs() -> List[int]:
    with _lock:
        return list(_runs)
