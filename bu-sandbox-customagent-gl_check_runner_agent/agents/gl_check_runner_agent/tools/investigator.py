"""
Step 8a — the Investigator: the only AI step.

It receives the exception, the evidence summaries with the top rows (not 2,000 rows), the signal
results, the check's CAUSE_HINTS and ALLOWED_FIXES, and the ACTIVE causes and fixes. It may ask for
up to EXTRA_QUERIES_MAX read-only queries; each goes through the query guard (tools/guard.py).
It has no database tool except that guarded read, and never a write tool.

Parallel AI calls are limited by a semaphore (PARALLEL_AI_CALLS) so the model's rate limit is not hit.
"""

from __future__ import annotations

import copy
import json
import threading
import time
import logging
import uuid
from typing import Any, Dict, List, Optional

from gl_check_runner_agent import model
from gl_check_runner_agent.schemas.investigation import ANSWER_SCHEMA
from gl_check_runner_agent.tools import evidence as ev_tools
from gl_check_runner_agent.tools import guard, writer
from gl_check_runner_agent.tools.config_loader import Config

logger = logging.getLogger(__name__)

SYSTEM = """You are the Investigator of the GL Audit Check Runner (Oracle EBS R12 General Ledger).
A check has found an exception. Explain the most likely cause and the fix, for an accountant.

Rules
1. Use only the evidence, signals and exception row given. Never invent a number, date, name or journal.
2. Every number, date or name you rely on must appear as a claim, so code can check it:
   AMOUNT {source:"E1",row:3,column:"accounted_dr",value:48200}   (column "net" = dr - cr)
   FIELD  {source:"E1",row:3,column:"je_source",value:"Manual"}
   TOTAL  {source:"E1",column:"net",value:1950,filter:{"je_source":"Manual"}}
   COUNT  {source:"E1",value:3,filter:{"je_source":"Manual"}}
   SIGNAL {source:"S1",value:"Partly"}  or  {source:"S1",column:"amount",value:48200}
          or a detail field exactly as shown: {source:"S9",column:"share_pct",value:96.1}  (percent, not 0.961)
   source "EXCEPTION" = the exception row (no row number). Row numbers are the "#" shown.
   Never claim a field that is empty or not shown; copy numbers exactly as they appear.
3. cause_code must be one of the ACTIVE causes listed. Prefer the check's cause hints when the evidence fits.
4. fix_code must be one of the ALLOWED FIXES of this check. Nothing else.
5. If the evidence does not support a cause, say so and set needs_investigation = true.
6. Extra queries (only when the evidence is not enough, at most {max_q}): one Oracle 11.2 SELECT each,
   only on these objects: {objects}. Use bind variables, not pasted values: {binds}.
   Filter tables that have a ledger column by :p_ledger_id. No FETCH FIRST (use ROWNUM).
   When you ask for extra queries, leave causes/fixes/claims empty; you will get the results.
7. Keep the explanation to 3-6 sentences in plain English.
"""


def _short(v: Any) -> Any:
    if isinstance(v, str) and len(v) > 80:
        return v[:77] + "..."
    if isinstance(v, float):
        return round(v, 2)
    return v


def _evidence_block(package: Dict[str, Dict[str, Any]], top: int) -> str:
    out = []
    for code, e in package.items():
        head = f"### {code} {e.get('name')}"
        if e.get("status") != "OK":
            out.append(f"{head}\nnot available: {e.get('reason')}")
            continue
        out.append(f"{head}\nrows: {e['row_count']}{' (more than the cap)' if e.get('truncated') else ''}"
                   f"\nsummary: {json.dumps(e.get('summary'), default=str)}")
        for i, r in enumerate(e["rows"][:top], 1):
            out.append(f"#{i} " + json.dumps({k: _short(v) for k, v in r.items()}, default=str))
        if e["row_count"] > top:
            out.append(f"... {e['row_count'] - top} more rows (counted in the summary; claims may use any row)")
    return "\n".join(out)


def build_prompt(rc, cfg: Config, exc_id: int, signals: List[Dict[str, Any]],
                 failed: Optional[List[Dict[str, Any]]], allow_queries: bool,
                 with_causes: bool = True) -> (str, str):
    info = rc.exceptions[exc_id]
    check = cfg.checks[info["check_code"]]
    t = cfg.check_type(check)
    causes = {k: v for k, v in cfg.causes.items()}
    fixes = [f for f in check.get("allowed_fixes_list", [])]
    binds = sorted(k for k in ev_tools.exception_binds(rc, check, info) if k.startswith("p_"))
    system = SYSTEM.replace("{max_q}", str(cfg.pi("EXTRA_QUERIES_MAX") if allow_queries else 0)) \
        .replace("{objects}", ", ".join(sorted(cfg.approved_objects))) \
        .replace("{binds}", ", ".join(":" + b for b in binds))
    parts = [
        f"## Check {check['check_code']} {check['name']} (type {t['type_code']} {t['name']}, "
        f"shape {info['shape']}, severity {check.get('severity')})",
        f"What it finds: {t.get('finds')}",
        f"Why it matters: {check.get('why_it_matters') or ''}",
        f"Ledger {rc.base_binds.get('_ledger_name')} ({rc.ledger_id}), period {rc.period_name}, "
        f"next period {rc.base_binds.get('p_next_period')}, tolerance {check.get('tolerance_num')}",
        "## Exception (source EXCEPTION)",
        json.dumps({k: _short(v) for k, v in info["row"].items()}, default=str),
        f"key {info['key']} · amount {info['amount']} · "
        + (f"seen before since run {info['previous'].get('first_seen_run_id') or info['previous'].get('run_id')}, "
           f"amount then {info['previous'].get('amount')}" if info.get("previous") else "new in this run"),
        "## Signals",
        "\n".join(f"{s['code']} {s['name']}: {s['value']}"
                  + (f" · amount {s['amount']}" if s.get("amount") is not None else "")
                  + (f" · {s['ref']}" if s.get("ref") else "")
                  + (f" · {json.dumps(s['detail'], default=str)}" if s.get("detail") else "") for s in signals),
        "## Evidence",
        _evidence_block(rc.evidence.get(exc_id, {}), cfg.pi("AI_PROMPT_TOP_ROWS")),
        f"## Cause hints for this check: {', '.join(check.get('cause_hints_list') or []) or 'none'}",
    ]
    if with_causes:                       # a batch lists the causes once, above all its exceptions
        parts += ["## ACTIVE causes (code: name -> default fix)", causes_block(cfg)]
    parts += [
        "## ALLOWED FIXES for this check",
        "\n".join(f"{f}: {cfg.fixes[f]['name']} — {cfg.fixes[f]['description']}" for f in fixes),
    ]
    if failed:
        parts += ["## Your previous answer had claims that code could not prove. Fix or drop them:",
                  "\n".join(f"- {c.get('kind')} {c.get('source')} {c.get('column') or ''} = {c.get('value')}: {c.get('why')}"
                            for c in failed)]
    return system, "\n".join(parts)


def causes_block(cfg: Config) -> str:
    return "\n".join(f"{k}: {v['name']} -> {v['default_fix_code']}" for k, v in cfg.causes.items())


# ── batching: several exceptions answered in ONE AI call ─────────────────────────────────────
# Each exception still runs its own steps. At the AI step it joins a batch; the batch is sent when it
# has AI_BATCH_SIZE exceptions or after AI_BATCH_WAIT_MS, whichever comes first. The instructions and
# the cause list go once per call. Each exception gets its own answer back; one missing from the reply
# falls back to a single call. Claim retries (attempt 2) and extra queries always use single calls.

BATCH_NOTE = """

You get SEVERAL exceptions in this message, each under "=== EXCEPTION <id> ===".
Answer each one on its own: use only that exception's row, signals and evidence for its claims
(sources E1, S9, EXCEPTION ... always mean the evidence of the exception you are answering).
Return ONE JSON object: {"answers": [ {"exception_id": <id>, ...the answer fields...}, ... ]}
with exactly one answer for every exception id given, in any order. extra_queries must be empty."""


def _batch_schema() -> Dict[str, Any]:
    item = copy.deepcopy(ANSWER_SCHEMA)
    item["properties"]["exception_id"] = {"type": "integer"}
    item["required"] = list(item.get("required") or []) + ["exception_id"]
    return {"type": "object", "properties": {"answers": {"type": "array", "items": item}}, "required": ["answers"]}


def _batch_answers(out: Any) -> List[Dict[str, Any]]:
    """The answers of a batch reply. Accepts {"answers": [...]}, a plain list, or any key holding the list."""
    if isinstance(out, list):
        return [a for a in out if isinstance(a, dict)]
    if isinstance(out, dict):
        if isinstance(out.get("answers"), list):
            return [a for a in out["answers"] if isinstance(a, dict)]
        for v in out.values():
            if isinstance(v, list) and v and isinstance(v[0], dict) and "exception_id" in v[0]:
                return [a for a in v if isinstance(a, dict)]
        if "exception_id" in out:                        # a batch of one answered without the list
            return [out]
    return []


class BatchMiss(Exception):
    """This exception got no usable answer from its batch: ask the AI for it alone."""


class AIBatcher:
    def __init__(self, rc, cfg: Config, size: int, wait_s: float):
        self.rc, self.cfg, self.size, self.wait_s = rc, cfg, max(1, size), max(0.05, wait_s)
        self.lock = threading.Lock()
        self.items: List[Dict[str, Any]] = []
        self.timer: Optional[threading.Timer] = None

    def ask(self, exc_id: int, part: str) -> Dict[str, Any]:
        item = {"id": exc_id, "part": part, "done": threading.Event(), "ans": None, "err": None}
        go = None
        with self.lock:
            self.items.append(item)
            if len(self.items) >= self.size:
                go, self.items = self.items, []
                if self.timer:
                    self.timer.cancel()
                    self.timer = None
            elif self.timer is None:
                self.timer = threading.Timer(self.wait_s, self._on_timer)
                self.timer.daemon = True
                self.timer.start()
        if go:
            self._send(go)
        item["done"].wait()
        if item["err"] is not None:
            raise item["err"]
        return item["ans"]

    def _on_timer(self):
        with self.lock:
            go, self.items, self.timer = self.items, [], None
        if go:
            self._send(go)

    def _send(self, batch: List[Dict[str, Any]]):
        rc, cfg = self.rc, self.cfg
        try:
            system = SYSTEM.replace("{max_q}", "0").replace("{objects}", "-").replace("{binds}", "-") + BATCH_NOTE
            user = "## ACTIVE causes (code: name -> default fix), the same for every exception\n" + causes_block(cfg) + \
                "\n\n" + "\n\n".join(f"=== EXCEPTION {it['id']} ===\n{it['part']}" for it in batch)
            with rc.ai_sem:
                t0 = time.time()
                out, u = model.chat_structured(system, user, _batch_schema(), temperature=cfg.pf("AI_TEMPERATURE"),
                                               timeout=cfg.pf("AI_TIMEOUT_SECONDS") * min(3.0, 1 + len(batch) / 4),
                                               trace_id=str(uuid.uuid4()),
                                               max_tokens=model.max_tokens_per_answer() * len(batch))
                secs = time.time() - t0
            rc.bump("ai_calls")
            rc.tick("ai", n=0, ai_ms=int(secs * 1000), ai_calls=1, busy_retries=int(u.get("retries", 0)),
                    batched=len(batch))
            by_id = {}
            for a in _batch_answers(out):
                try:
                    by_id[int(a.get("exception_id"))] = a
                except (TypeError, ValueError):
                    continue
            share_in, share_out = u["tokens_in"] // len(batch), u["tokens_out"] // len(batch)
            for it in batch:
                a = by_id.get(int(it["id"]))
                if a is None:
                    it["err"] = BatchMiss(f"no answer for {it['id']} in the batch reply")
                else:
                    a.pop("exception_id", None)
                    a.update(tokens_in=max(1, share_in), tokens_out=max(1, share_out), batch_size=len(batch))
                    it["ans"] = a
            missing = sum(1 for it in batch if it["err"] is not None)
            if missing:
                rc.tick("ai", n=0, batch_missing=missing,
                        batch_error=f"{missing} of {len(batch)} answers missing from a batch reply")
        except Exception as e:  # noqa: BLE001  the whole call failed: every member tries alone
            why = f"{type(e).__name__}: {str(e)[:300]}"
            logger.warning("batch of %s failed, asking one by one: %s", len(batch), why)
            rc.tick("ai", n=0, batch_failed=1, batch_error=why)
            for it in batch:
                it["err"] = BatchMiss(f"batch call failed: {why}")
        finally:
            for it in batch:
                it["done"].set()


def _batcher(rc, cfg: Config) -> Optional[AIBatcher]:
    size = cfg.pi("AI_BATCH_SIZE")
    if size <= 1:
        return None
    with rc.lock:
        b = getattr(rc, "ai_batcher", None)
        if b is None:
            b = AIBatcher(rc, cfg, size, cfg.pi("AI_BATCH_WAIT_MS") / 1000.0)
            rc.ai_batcher = b
        return b


def _ask(cfg: Config, system: str, user: str, trace_id: str):
    return model.chat_structured(system, user, ANSWER_SCHEMA, temperature=cfg.pf("AI_TEMPERATURE"),
                                 timeout=cfg.pf("AI_TIMEOUT_SECONDS"), trace_id=trace_id)


def investigate(rc, cfg: Config, exc_id: int, signals: List[Dict[str, Any]], attempt_no: int,
                failed: Optional[List[Dict[str, Any]]]) -> Dict[str, Any]:
    info = rc.exceptions[exc_id]
    check = cfg.checks[info["check_code"]]
    if (not model.llm_configured() or exc_id in (getattr(rc, "rules_only", None) or ())
            or getattr(rc, "ai_down", None)):
        ans = rules_answer(cfg, check, info, signals)
        ans.update(model=model.model_name(), trace_id=None, tokens_in=0, tokens_out=0)
        return ans
    trace_id = str(uuid.uuid4())
    tokens_in = tokens_out = 0
    ai_secs, ai_calls, busy = 0.0, 0, 0
    allow_q = attempt_no == 1 and cfg.pi("EXTRA_QUERIES_MAX") > 0
    batcher = _batcher(rc, cfg) if attempt_no == 1 and not allow_q else None
    if batcher is not None:                                   # several exceptions in one AI call
        _sys, part = build_prompt(rc, cfg, exc_id, signals, failed, False, with_causes=False)
        try:
            ans = batcher.ask(exc_id, part)
            ans.setdefault("extra_queries", [])
            ans.update(model=model.model_name(), trace_id=None, ai_ms=0, ai_calls=0, busy_retries=0)
            rc.bump("tokens_in", ans["tokens_in"])
            rc.bump("tokens_out", ans["tokens_out"])
            return ans
        except BatchMiss as e:
            logger.info("exception %s: %s - asking alone", exc_id, e)
    with rc.ai_sem:
        system, user = build_prompt(rc, cfg, exc_id, signals, failed, allow_q)
        t_call = time.time()
        ans, u = _ask(cfg, system, user, trace_id)
        ai_secs, ai_calls, busy = ai_secs + time.time() - t_call, ai_calls + 1, busy + int(u.get("retries", 0))
        rc.bump("ai_calls")
        tokens_in += u["tokens_in"]
        tokens_out += u["tokens_out"]
    asked = (ans.get("extra_queries") or [])[: cfg.pi("EXTRA_QUERIES_MAX")] if allow_q else []
    if asked:
        results = run_extra_queries(rc, cfg, exc_id, asked)
        with rc.ai_sem:
            system, user = build_prompt(rc, cfg, exc_id, signals, failed, False)
            user += "\n## Results of your extra queries\n" + "\n".join(results) + \
                "\nNow answer. extra_queries must be empty."
            t_call = time.time()
            ans, u = _ask(cfg, system, user, trace_id)
            ai_secs, ai_calls, busy = ai_secs + time.time() - t_call, ai_calls + 1, busy + int(u.get("retries", 0))
            rc.bump("ai_calls")
            tokens_in += u["tokens_in"]
            tokens_out += u["tokens_out"]
    ans["extra_queries"] = asked
    ans.update(ai_ms=int(ai_secs * 1000), ai_calls=ai_calls, busy_retries=busy)
    ans.update(model=model.model_name(), trace_id=trace_id, tokens_in=tokens_in, tokens_out=tokens_out)
    rc.bump("tokens_in", tokens_in)
    rc.bump("tokens_out", tokens_out)
    return ans


def run_extra_queries(rc, cfg: Config, exc_id: int, asked: List[Dict[str, Any]]) -> List[str]:
    info = rc.exceptions[exc_id]
    check = cfg.checks[info["check_code"]]
    buf = rc.buffer(info["check_code"])
    available = {k: v for k, v in ev_tools.exception_binds(rc, check, info).items() if k.startswith("p_")}
    cap = cfg.pi("EXTRA_QUERY_ROW_CAP")
    out = []
    n = len([k for k in rc.evidence.get(exc_id, {}) if k.startswith("X")])
    for q in asked:
        sql, reason = str(q.get("sql") or ""), str(q.get("reason") or "")[:1000]
        why, binds = guard.check(sql, cfg, available)
        if why:
            rc.bump("guard_rejects")
            buf.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
                "GUARD_REJECT", "EXCEPTION", exc_id, sql, None,
                {"run_id": rc.run_id, "reason": why, "asked_because": reason}, rc.started_by))
            out.append(f"REJECTED ({why}): {sql[:300]}")
            continue
        try:
            rows, ms = guard.run(sql, binds, cap, cfg.pf("GUARD_TIMEOUT_SECONDS"))
        except Exception as e:  # noqa: BLE001
            buf.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
                "QUERY", "EXCEPTION", exc_id, sql, None,
                {"run_id": rc.run_id, "origin": "EXTRA", "error": str(e)[:1000]}, rc.started_by))
            out.append(f"FAILED ({str(e)[:200]}): {sql[:300]}")
            continue
        rc.bump("queries")
        n += 1
        label = f"X{n}"
        ev_tools.add_extra(rc, exc_id, label, reason, sql, rows, cap)
        buf.add("RAC_GL_AUDIT_AUDIT_LOG", writer.audit_row(
            "QUERY", "EXCEPTION", exc_id, sql, len(rows),
            {"run_id": rc.run_id, "origin": "EXTRA", "label": label, "ms": ms, "reason": reason}, rc.started_by))
        lines = [f"### {label} ({len(rows)} rows) — {reason}"]
        lines += [f"#{i} " + json.dumps({k: _short(v) for k, v in r.items()}, default=str)
                  for i, r in enumerate(rows[: cfg.pi("AI_PROMPT_TOP_ROWS")], 1)]
        out.append("\n".join(lines))
    return out


# ============================================================================
# Rules investigator (LLM_PROVIDER=none): same output, same claims check
# ============================================================================

_SUPPORT = {"Yes", "Scheduled", "Partly", "Same"}


def _m(v) -> str:
    return "n/a" if v is None else f"{float(v):,.2f}"


def rules_answer(cfg: Config, check: Dict[str, Any], info: Dict[str, Any], signals: List[Dict[str, Any]]):
    sig = {s["code"]: s for s in signals}
    hints = [c for c in (check.get("cause_hints_list") or []) if c in cfg.causes]

    def on(code):
        return sig.get(code, {}).get("value") in _SUPPORT

    causes: List[Dict[str, Any]] = []

    def add(code, conf, why):
        if code in cfg.causes and code not in [c["cause_code"] for c in causes]:
            causes.append({"cause_code": code, "confidence": conf, "why": why})

    if on("S1"):
        d1 = sig["S1"].get("detail") or {}
        add("C-TIM", "HIGH" if sig["S1"]["value"] in ("Scheduled", "Yes") else "MEDIUM",
            f"{_m(sig['S1']['amount'])} reverses in {d1.get('reversal_period') or d1.get('next_period') or 'the next period'}"
            f" ({sig['S1']['ref']})")
    if on("S18"):
        add("C-SLM", "HIGH", f"manual GL lines of {_m(sig['S18']['amount'])} explain the difference")
    if on("S19"):
        add("C-XFR", "HIGH", f"entries of {_m(sig['S19']['amount'])} not transferred or posted")
    if on("S2") and ("C-MAN" in hints or info["shape"] in ("acct", "sldiff")):
        add("C-MAN", "MEDIUM", f"manual journal lines of {_m(sig['S2']['amount'])} on the account")
    if on("S9") and info["shape"] == "acct" and not causes:
        add(hints[0] if hints else "C-ONE", "MEDIUM", f"one line explains the balance ({sig['S9']['ref']})")
    if not causes and hints:
        add(hints[0], "LOW", "the check's usual cause; the signals do not confirm it")

    allowed = check.get("allowed_fixes_list") or []
    fixes = []
    for c in causes:
        f = cfg.causes[c["cause_code"]]["default_fix_code"]
        f = f if f in allowed else ("INVESTIGATE" if "INVESTIGATE" in allowed else (allowed[0] if allowed else None))
        if f and f not in [x["fix_code"] for x in fixes]:
            fixes.append({"fix_code": f, "why": f"standard fix for {c['cause_code']}", "journal_hint": None})

    claims = []
    if info.get("amount") is not None:
        claims.append({"kind": "AMOUNT", "source": "EXCEPTION", "column": "exception_amount",
                       "value": info["amount"], "text": f"The exception amount is {info['amount']:,.2f}"})
    for code in ("S1", "S2", "S9", "S18", "S19", "S21", "S24"):
        s = sig.get(code)
        if s and s["value"] not in ("Unknown", "No"):
            claims.append({"kind": "SIGNAL", "source": code, "value": s["value"], "text": f"{s['name']}: {s['value']}"})
            if s.get("amount") is not None:
                claims.append({"kind": "SIGNAL", "source": code, "column": "amount", "value": s["amount"],
                               "text": f"{s['name']} amount {_m(s['amount'])}"})
    strong = [c for c in causes if c["confidence"] != "LOW"]
    names = [cfg.causes[c["cause_code"]]["name"].lower() for c in causes]
    explanation = (f"{check['name']}: {info['key']} shows {info['amount']:,.2f}. " if info.get("amount") is not None
                   else f"{check['name']}: {info['key']}. ")
    explanation += ("Most likely cause: " + "; ".join(f"{n} — {c['why']}" for n, c in zip(names, causes)) + "."
                    if causes else "No cause could be matched to the evidence.")
    if not strong:
        explanation += " The signals do not confirm a cause, so this needs a person to look at it."
    return {"extra_queries": [], "causes": causes, "fixes": fixes, "explanation": explanation,
            "claims": claims, "needs_investigation": not strong}
