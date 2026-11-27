"""
REST API for the Run now app (and anything else that wants run results). All reads use GLAUDIT_RO;
the only write path is starting a run (the graph writes through GLAUDIT_WRITER).

  GET  /api/health                     database + AI model
  GET  /api/meta                       ledgers, parameters, last run, AI model, demo flag
  GET  /api/periods/{ledger_id}        GL_PERIOD_STATUSES (GL)
  GET  /api/checks                     RAC_GL_AUDIT_CHECKS with the SQL revision the runner would use
  POST /api/runs                       start a run (RUN_NOW) -> {run_id}; runs in the background
  GET  /api/runs                       recent RAC_GL_AUDIT_RUNS
  GET  /api/runs/{id}                  run + per-check results + exceptions with the latest AI answer
  GET  /api/runs/{id}/events           live progress (Server-Sent Events)
  GET  /api/runs/{id}/log              RAC_GL_AUDIT_AUDIT_LOG rows of the run (queries, guard rejections ...)
  GET  /api/runs/{id}/export.xlsx      Excel of the run's exceptions (check, account, exception, fix ...)
  GET  /api/exceptions                 exceptions + latest AI answer; filters ledger_id, period_name, run, check_code,
                                       state, flag (run = latest (default) | all | <run_id>)
  GET  /api/exceptions/filters         ledgers, periods, runs and checks for the Exceptions page filters
  GET  /api/exceptions/export.xlsx     Excel of the same list (same filters)
  GET  /api/exceptions/{id}            exception, evidence, signal results, every AI answer attempt, history, trace
Reversal and child journals (GL_JE_HEADERS.REVERSED_JE_HEADER_ID / PARENT_JE_HEADER_ID) are left out of
every exception list (EXCLUDE_REVERSAL_JOURNALS = Y).
  POST /api/chat                       {"message"} -> the agent (same as platform mode)
  POST /api/cache/clear                drop the in-memory config cache
Set AGENT_API_KEY to require the x-api-key header.
"""

from __future__ import annotations

import asyncio
import json
import logging
from typing import Any, Dict, List, Optional, Tuple

from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse, Response, StreamingResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

import gl_check_runner_agent as settings
from gl_check_runner_agent import check_runner, model
from gl_check_runner_agent.schemas.run_input import RunRequest
from gl_check_runner_agent.tools import accounts, config_loader, db, events, export, periods, reversals, run_cache

logger = logging.getLogger(__name__)
T = db.T


def _json(v: Any, default: Any = None) -> Any:
    if v in (None, ""):
        return default
    try:
        return json.loads(v)
    except (TypeError, ValueError):
        return default


def _rows(sql: str, binds: Optional[Dict[str, Any]] = None, n: int = 5000) -> List[Dict[str, Any]]:
    return db.ro_rows(sql, binds or {}, n)


def _param(key: str) -> str:
    """One RAC_GL_AUDIT_PARAMETERS value (falls back to the built-in default)."""
    try:
        r = _rows(f"SELECT param_value FROM {T('RAC_GL_AUDIT_PARAMETERS')} WHERE param_key = :k", {"k": key}, 1)
        if r and r[0].get("param_value") not in (None, ""):
            return str(r[0]["param_value"])
    except Exception:  # noqa: BLE001
        pass
    return settings.PARAM_DEFAULTS.get(key, "")


def _rev(je_col: str = "e.je_header_id") -> str:
    """AND NOT EXISTS (reversal / child journal) when EXCLUDE_REVERSAL_JOURNALS is on."""
    return reversals.not_reversal_sql(je_col) if reversals.is_on(_param("EXCLUDE_REVERSAL_JOURNALS")) else ""


def _in(name: str, values: List[Any]) -> Tuple[str, Dict[str, Any]]:
    """':name0, :name1 ...' and the binds."""
    return ", ".join(f":{name}{i}" for i in range(len(values))), {f"{name}{i}": v for i, v in enumerate(values)}


def _exceptions(run_ids: List[int], check_code: Optional[str] = None, state: str = "ACTIVE",
                flag: Optional[str] = None, limit: int = 20000) -> List[Dict[str, Any]]:
    """Exceptions of the given runs with the latest AI answer (reversal / child journals left out)."""
    if not run_ids:
        return []
    ins, binds = _in("r", run_ids)
    where = [f"e.run_id IN ({ins})"]
    if check_code:
        where.append("e.check_code = :check_code")
        binds["check_code"] = check_code
    st = (state or "ACTIVE").upper()
    if st == "ACTIVE":
        where.append("e.run_state <> 'CLEARED'")
    elif st in ("NEW", "OPEN", "CLEARED"):
        where.append("e.run_state = :run_state")
        binds["run_state"] = st
    if flag == "needs":
        where.append("a.needs_investigation = 'Y'")
    elif flag == "failed":
        where.append("a.claims_passed = 'N'")
    elif flag == "passed":
        where.append("a.claims_passed = 'Y' AND a.needs_investigation = 'N'")
    rows = _rows(f"""
SELECT e.exception_id, e.run_id, e.ledger_id, e.period_name, e.check_code, c.name AS check_name, c.severity,
       e.type_code, e.variant_key, e.shape_code, e.exception_key, e.company, e.account, e.ccid, e.group_value, e.item_ref,
       e.je_header_id, e.je_line_num, jh.name AS je_name, e.amount, e.run_state, e.first_seen_run_id, e.status,
       a.attempt_no, a.causes_json, a.fixes_json, a.explanation, a.claims_passed, a.needs_investigation, a.model
FROM   {T('RAC_GL_AUDIT_EXCEPTIONS')} e
JOIN   {T('RAC_GL_AUDIT_CHECKS')} c ON c.check_code = e.check_code
LEFT   JOIN gl_je_headers jh ON jh.je_header_id = e.je_header_id
LEFT   JOIN (SELECT x.* FROM {T('RAC_GL_AUDIT_AI_ANSWERS')} x
              WHERE  x.run_id IN ({ins})
              AND    x.attempt_no = (SELECT MAX(y.attempt_no) FROM {T('RAC_GL_AUDIT_AI_ANSWERS')} y
                                     WHERE y.exception_id = x.exception_id)) a
       ON a.exception_id = e.exception_id
WHERE  {' AND '.join(where)}{_rev()}
ORDER  BY e.run_id DESC, CASE e.run_state WHEN 'CLEARED' THEN 1 ELSE 0 END, ABS(NVL(e.amount, 0)) DESC""", binds, limit)
    for e in rows:
        e["causes"] = _json(e.pop("causes_json"), [])
        e["fixes"] = _json(e.pop("fixes_json"), [])
    return accounts.fill(rows)


def _ledger_names() -> Dict[Any, str]:
    try:
        return {l["ledger_id"]: l.get("name") for l in periods.ledgers()}
    except Exception:  # noqa: BLE001
        return {}


RUN_COLS = ("run_id, ledger_id, period_name, trigger_type, started_by, started_at, ended_at, status, "
            "checks_run, exceptions_found, error_text")


def _pick_runs(ledger_id: Optional[int], period_name: Optional[str], run: Optional[str]) -> List[Dict[str, Any]]:
    """run = <run_id> | 'all' (every finished run) | 'latest' / empty (latest finished run per ledger + period)."""
    run = (run or "latest").strip().lower()
    if run.isdigit():
        return _rows(f"SELECT {RUN_COLS} FROM {T('RAC_GL_AUDIT_RUNS')} WHERE run_id = :run_id", {"run_id": int(run)}, 1)
    where, binds = ["status IN ('COMPLETE', 'PARTIAL')"], {}
    if ledger_id is not None:
        where.append("ledger_id = :ledger_id")
        binds["ledger_id"] = ledger_id
    if period_name:
        where.append("period_name = :period_name")
        binds["period_name"] = period_name
    w = " AND ".join(where)
    if run == "all":
        return _rows(f"SELECT {RUN_COLS} FROM {T('RAC_GL_AUDIT_RUNS')} WHERE {w} ORDER BY run_id DESC", binds, 200)
    return _rows(f"""
SELECT {RUN_COLS} FROM {T('RAC_GL_AUDIT_RUNS')}
WHERE  run_id IN (SELECT MAX(run_id) FROM {T('RAC_GL_AUDIT_RUNS')} WHERE {w} GROUP BY ledger_id, period_name)
ORDER  BY run_id DESC""", binds, 200)


def _names(table: str, key: str) -> Dict[str, str]:
    try:
        return {r[key]: r["name"] for r in _rows(f"SELECT {key}, name FROM {T(table)}")}
    except Exception:  # noqa: BLE001
        return {}


def _xlsx(rows: List[Dict[str, Any]], about: List[Tuple[str, Any]], filename: str) -> Response:
    data = export.build(rows, about, _names("RAC_GL_AUDIT_FIX_TYPES", "fix_code"),
                        _names("RAC_GL_AUDIT_CAUSES", "cause_code"), _ledger_names())
    return Response(data, media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                    headers={"Content-Disposition": f'attachment; filename="{filename}"',
                             "Access-Control-Expose-Headers": "Content-Disposition"})


def _trace(e: Dict[str, Any], ev: List[Dict[str, Any]], sig: List[Dict[str, Any]],
           ans: List[Dict[str, Any]], reused_from: Optional[int]) -> List[Dict[str, Any]]:
    """What happened to this exception in its run, in step order, from RAC_GL_AUDIT_AUDIT_LOG and the child rows.
    Times come from the audit log (one clock); steps without a log row borrow the time of the step before."""
    eid, run_id = e["exception_id"], e["run_id"]
    log = _rows(f"""
SELECT log_id, event_time, action, object_type, object_key, row_count, detail_json
FROM   {T('RAC_GL_AUDIT_AUDIT_LOG')}
WHERE  (object_type = 'EXCEPTION' AND object_key = :eid)
   OR  (object_type = 'CHECK' AND object_key = :ck)
ORDER  BY log_id""", {"eid": str(eid), "ck": f"{run_id}:{e['check_code']}"}, 2000)
    steps: List[Tuple[int, int, str, str, str]] = []           # (step, log order, time, kind, text)
    hhmmss = lambda t: str(t or "")[11:19]  # noqa: E731

    def add(step: int, n: int, t: Any, text: str, kind: str = "info"):
        steps.append((step, n, hhmmss(t), kind, text))

    ev_names = {x["evidence_code"]: x.get("name") for x in ev}
    std: List[Dict[str, Any]] = []
    last_ai = None
    for n, l in enumerate(log):
        d = _json(l.get("detail_json"), {}) or {}
        t = l["event_time"]
        if l["object_type"] == "CHECK":
            if l["action"] == "QUERY" and d.get("purpose"):
                if d.get("dropped_rows"):
                    add(2, n, t, f"{d['dropped_rows']} row(s) of reversal / child journals left out", "warn")
            elif l["action"] == "QUERY":
                rule = f" (rule {d['rule']})" if d.get("rule") else ""
                ms = f", {d['ms']} ms" if d.get("ms") is not None else ""
                add(1, n, t, f"Check query{rule} found {l.get('row_count') or 0} row(s) (SQL tool, read only{ms})")
            elif l["action"] == "CHECK_FAILED":
                add(1, n, t, f"Check failed: {d.get('error', '')}", "bad")
            continue
        if l["action"] == "QUERY" and d.get("evidence"):
            std.append({**d, "time": t, "rows": l.get("row_count")})
        elif l["action"] == "QUERY" and d.get("origin") == "EXTRA":
            if d.get("error"):
                add(5, n, t, f"AI extra query failed: {d['error']}", "bad")
            else:
                add(5, n, t, f"AI extra query {d.get('label') or ''} ran: {l.get('row_count') or 0} row(s)"
                             + (f" — {d['reason']}" if d.get("reason") else ""), "ai")
        elif l["action"] == "GUARD_REJECT":
            add(5, n, t, f"AI extra query refused by the query guard: {d.get('reason', '')}", "bad")
        elif l["action"] == "AI_ANSWER":
            last_ai = t
            causes = ", ".join(d.get("causes") or []) or "no cause"
            add(5, n, t, f"Investigator answered (attempt {d.get('attempt', 1)}, {d.get('model') or 'rules'}): {causes}"
                         + (f" — {d['error']}" if d.get("error") else ""), "ai")
            a = next((x for x in ans if x.get("attempt_no") == d.get("attempt")), None)
            if a is not None:
                cl = a.get("claims") or []
                ok = sum(1 for c in cl if c.get("passed"))
                add(5, n, t, f"{ok} of {len(cl)} claims passed the code check",
                    "ok" if a.get("claims_passed") == "Y" else "bad")
    ev_time = std[-1]["time"] if std else None
    if std:
        codes = []
        for x in std:
            c = x["evidence"] + (f"/{x['variant']}" if x.get("variant") not in (None, "BASE") else "")
            nm = ev_names.get(x["evidence"])
            codes.append(f"{c} {nm}" if nm and nm != x["evidence"] else c)
        add(3, 0, std[0]["time"], f"Evidence {', '.join(codes)} gathered ({sum(int(x['rows'] or 0) for x in std)} rows)")
    elif ev and not reused_from:
        add(3, 0, None, f"Evidence {', '.join(x['evidence_code'] for x in ev if x.get('origin') != 'EXTRA')} "
                        "gathered (from the run's evidence cache)")
    if sig and not reused_from:
        yes = sum(1 for x in sig if str(x.get("result_value") or "").lower() in ("yes", "partly", "scheduled", "same"))
        add(4, 0, ev_time, f"{len(sig)} signals worked out ({yes} yes or partly)")
    if reused_from:
        add(6, 0, None, f"Unchanged since the last run: evidence, signals and AI answer copied from exception "
                        f"{reused_from} (no queries, no AI call)", "ok")
    add(7, 0, last_ai, "Saved to the RAC_GL_AUDIT_ tables (writer, one commit for the check)")
    steps.sort(key=lambda x: (x[0], x[1]))
    out, prev = [], ""
    for _, _, t, kind, text in steps:
        prev = t or prev
        out.append({"time": t or prev, "kind": kind, "text": text})
    return out


class ChatIn(BaseModel):
    message: str
    thread_id: Optional[str] = None
    user_name: Optional[str] = None


def create_app() -> FastAPI:
    app = FastAPI(title="GL Audit Check Runner", version="1.0")
    app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

    @app.middleware("http")
    async def key_guard(request: Request, call_next):
        if settings.AGENT_API_KEY and request.url.path.startswith("/api/") and request.url.path != "/api/health":
            if request.headers.get("x-api-key") != settings.AGENT_API_KEY:
                return JSONResponse({"error": "missing or wrong x-api-key"}, status_code=401)
        return await call_next(request)

    @app.exception_handler(db.DBError)
    async def dberr(_, e: db.DBError):
        return JSONResponse({"error": f"Database: {e}"}, status_code=500)

    @app.get("/api/health")
    def health():
        return {"version": settings.APP_VERSION, "db": db.health(), "llm": {"provider": model.llm_provider(), "model": model.model_name(),
                                           "configured": model.llm_configured()}, "demo_mode": settings.DEMO_MODE}

    @app.get("/api/health/llm")
    def health_llm():
        return model.test_llm()

    @app.get("/api/meta")
    def meta():
        errors = {}
        try:
            ledgers = periods.ledgers()
        except Exception as e:  # noqa: BLE001
            ledgers, errors["ledgers"] = [], str(e)[:300]
        try:
            params = {r["param_key"]: r["param_value"] for r in _rows(f"SELECT param_key, param_value FROM {T('RAC_GL_AUDIT_PARAMETERS')}")}
        except Exception as e:  # noqa: BLE001
            params, errors["parameters"] = {}, str(e)[:300]
        last = None
        try:
            r = _rows(f"SELECT run_id, ledger_id, period_name, status, started_at FROM {T('RAC_GL_AUDIT_RUNS')} "
                      f"ORDER BY run_id DESC", {}, 1)
            last = r[0] if r else None
        except Exception as e:  # noqa: BLE001
            errors["runs"] = str(e)[:300]
        last_n = None
        try:                                    # badge on "Exceptions": new + open of the last finished run
            fin = _rows(f"SELECT MAX(run_id) AS run_id FROM {T('RAC_GL_AUDIT_RUNS')} WHERE status IN ('COMPLETE', 'PARTIAL')", {}, 1)
            if fin and fin[0].get("run_id"):
                last_n = _rows(f"SELECT COUNT(*) AS n FROM {T('RAC_GL_AUDIT_EXCEPTIONS')} e WHERE e.run_id = :r "
                               f"AND e.run_state <> 'CLEARED'{_rev()}", {"r": fin[0]["run_id"]}, 1)[0]["n"]
        except Exception:  # noqa: BLE001
            pass
        return {"last_run_exceptions": last_n, "version": settings.APP_VERSION, "brand": settings.APP_BRAND, "app_title": settings.APP_TITLE, "demo_mode": settings.DEMO_MODE,
                "allow_in_test_sql": settings.ALLOW_IN_TEST_SQL, "default_user": settings.DEFAULT_USER,
                "ledgers": ledgers, "parameters": params, "last_run": last, "active_runs": run_cache.active_runs(),
                "llm": {"provider": model.llm_provider(), "model": model.model_name(), "configured": model.llm_configured()},
                "errors": errors}

    @app.get("/api/periods/{ledger_id}")
    def get_periods(ledger_id: int):
        ps = periods.periods(ledger_id)
        opened = [p for p in ps if p.get("closing_status") == "O"]
        return {"periods": [{"period_name": p["period_name"], "status": p.get("closing_status"),
                             "start_date": str(p["start_date"]), "end_date": str(p["end_date"])} for p in reversed(ps)],
                "default_period": opened[0]["period_name"] if opened else (ps[-1]["period_name"] if ps else None)}

    @app.get("/api/checks")
    def checks():
        rows = _rows(f"""
SELECT c.check_code, c.name, c.type_code, c.variant_key, c.area, c.status, c.severity, c.tolerance, c.owner,
       c.cause_hints, c.allowed_fixes, c.settings_json, t.name AS type_name, t.shape_code, t.family_code
FROM   {T('RAC_GL_AUDIT_CHECKS')} c JOIN {T('RAC_GL_AUDIT_CHECK_TYPES')} t ON t.type_code = c.type_code""")
        try:
            cfg, _, _ = config_loader.load()
        except Exception as e:  # noqa: BLE001
            cfg = None
            logger.warning("config: %s", e)
        out = []
        for r in rows:
            v = cfg.variants.get((r["type_code"], r["variant_key"])) if cfg else None
            r["runnable_revision"] = v["revision_no"] if v else None
            r["sql_status"] = v["status"] if v else None
            r["problem"] = (cfg.problems.get(r["check_code"]) if cfg and r["status"] == "ACTIVE" else None)
            r["evidence"] = [f"{e['evidence_code']}/{e['evidence_variant']}" for e in
                             (cfg.type_evidence.get((r["type_code"], r["variant_key"]), []) if cfg else [])]
            r["signals"] = cfg.shape_signals.get(r["shape_code"], []) if cfg else []
            out.append(r)
        out.sort(key=lambda r: (r["status"] != "ACTIVE", config_loader._check_sort(r["check_code"])))
        return {"checks": out, "fingerprint": cfg.fingerprint if cfg else None,
                "allow_in_test_sql": cfg.allow_in_test if cfg else settings.ALLOW_IN_TEST_SQL}

    @app.post("/api/runs")
    def start_run(req: RunRequest):
        rid = check_runner.start_background(req.ledger_id, req.period_name, req.trigger_type,
                                            req.started_by.upper(), req.check_codes)
        return {"run_id": rid}

    @app.get("/api/runs")
    def runs(limit: int = 30):
        rows = _rows(f"SELECT run_id, ledger_id, period_name, trigger_type, started_by, started_at, ended_at, status, "
                     f"checks_run, exceptions_found, error_text FROM {T('RAC_GL_AUDIT_RUNS')} ORDER BY run_id DESC",
                     {}, max(1, min(limit, 500)))
        return {"runs": rows}

    @app.get("/api/runs/{run_id}")
    def run(run_id: int):
        r = _rows(f"SELECT * FROM {T('RAC_GL_AUDIT_RUNS')} WHERE run_id = :run_id", {"run_id": run_id}, 1)
        if not r:
            raise HTTPException(404, f"Run {run_id} not found")
        r = r[0]
        snap = _json(r.pop("config_snapshot_json"), {})
        exc = _rows(f"""
SELECT e.exception_id, e.check_code, c.name AS check_name, c.severity, e.shape_code, e.exception_key, e.company,
       e.account, e.ccid, e.group_value, e.je_header_id, e.amount, e.run_state, e.first_seen_run_id, e.status,
       a.attempt_no, a.causes_json, a.fixes_json, a.explanation, a.claims_passed, a.needs_investigation, a.model
FROM   {T('RAC_GL_AUDIT_EXCEPTIONS')} e
JOIN   {T('RAC_GL_AUDIT_CHECKS')} c ON c.check_code = e.check_code
LEFT   JOIN (SELECT x.* FROM {T('RAC_GL_AUDIT_AI_ANSWERS')} x
              WHERE  x.run_id = :run_id
              AND    x.attempt_no = (SELECT MAX(y.attempt_no) FROM {T('RAC_GL_AUDIT_AI_ANSWERS')} y
                                     WHERE y.exception_id = x.exception_id)) a
       ON a.exception_id = e.exception_id
WHERE  e.run_id = :run_id{_rev()}
ORDER  BY CASE e.run_state WHEN 'CLEARED' THEN 1 ELSE 0 END, ABS(NVL(e.amount, 0)) DESC""", {"run_id": run_id}, 20000)
        for e in exc:
            e["causes"] = _json(e.pop("causes_json"), [])
            e["fixes"] = _json(e.pop("fixes_json"), [])
            e["reused_from"] = (snap.get("reused_from") or {}).get(str(e["exception_id"]))
        accounts.fill(exc)
        checks = []
        for c in snap.get("checks", []):
            code = c["check_code"]
            checks.append({**c, "ms": (snap.get("check_ms") or {}).get(code),
                           "error": (snap.get("checks_failed") or {}).get(code),
                           "exceptions": sum(1 for e in exc if e["check_code"] == code and e["run_state"] != "CLEARED"),
                           "cleared": sum(1 for e in exc if e["check_code"] == code and e["run_state"] == "CLEARED")})
        return {"run": r, "snapshot": {k: v for k, v in snap.items()
                                       if k not in ("checks", "parameters", "signals", "reused_from")},
                "parameters": snap.get("parameters", {}), "checks": checks, "exceptions": exc,
                "active": run_id in run_cache.active_runs()}

    @app.get("/api/runs/{run_id}/progress")
    def run_progress(run_id: int):
        """Live progress of each step (for the vertical flow on the Run now page)."""
        if run_id in run_cache.active_runs():
            try:
                p = run_cache.get(run_id).progress()
                p["status"] = "RUNNING"
                return p
            except KeyError:
                pass
        r = _rows(f"SELECT status, ended_at, exceptions_found, error_text, config_snapshot_json "
                  f"FROM {T('RAC_GL_AUDIT_RUNS')} WHERE run_id = :run_id", {"run_id": run_id}, 1)
        p = run_cache.final_progress(run_id)
        if not r:
            return p or {"run_id": run_id, "status": "STARTING", "elapsed": 0, "stages": {}}
        r = r[0]
        snap = _json(r.get("config_snapshot_json"), {}) or {}
        p = dict(p or snap.get("progress") or {"run_id": run_id, "elapsed": snap.get("seconds"), "stages": {}})
        p.update(status=r["status"] if r["status"] != "RUNNING" or run_id in run_cache.active_runs() else "RUNNING",
                 exceptions_found=r.get("exceptions_found"), error_text=r.get("error_text"))
        if snap.get("seconds") is not None:
            p["elapsed"] = snap["seconds"]
        return p

    @app.get("/api/runs/{run_id}/log")
    def run_log(run_id: int, limit: int = 2000):
        rows = _rows(f"""
SELECT log_id, event_time, user_name, agent, action, object_type, object_key, query_text, row_count, detail_json
FROM   {T('RAC_GL_AUDIT_AUDIT_LOG')}
WHERE  object_key = :rid OR object_key LIKE :rprefix
   OR (object_type = 'EXCEPTION' AND object_key IN
       (SELECT TO_CHAR(exception_id) FROM {T('RAC_GL_AUDIT_EXCEPTIONS')} WHERE run_id = :run_id))
ORDER  BY log_id""", {"rid": str(run_id), "rprefix": f"{run_id}:%", "run_id": run_id}, max(1, min(limit, 20000)))
        for r in rows:
            r["detail"] = _json(r.pop("detail_json"), {})
        return {"log": rows}

    @app.get("/api/runs/{run_id}/events")
    async def run_events(run_id: int, request: Request):
        async def gen():
            n, idle = 0, 0
            while True:
                if await request.is_disconnected():
                    break
                evs = events.since(run_id, n)
                n += len(evs)
                for ev in evs:
                    yield f"data: {json.dumps(ev, default=str)}\n\n"
                    if ev.get("done"):
                        return
                if not evs:
                    idle += 1
                    if run_id not in run_cache.active_runs() and idle > 6:
                        yield f"data: {json.dumps({'node': 'finish_run', 'message': 'not running', 'done': True})}\n\n"
                        return
                    yield ": keep-alive\n\n"
                await asyncio.sleep(0.5)
        return StreamingResponse(gen(), media_type="text/event-stream",
                                 headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"})

    @app.get("/api/runs/{run_id}/export.xlsx")
    def run_export(run_id: int, state: str = "ACTIVE"):
        r = _pick_runs(None, None, str(run_id))
        if not r:
            raise HTTPException(404, f"Run {run_id} not found")
        r = r[0]
        rows = _exceptions([run_id], state=state)
        about = [("Run", run_id), ("Ledger", f"{_ledger_names().get(r['ledger_id']) or ''} ({r['ledger_id']})"),
                 ("Period", r["period_name"]), ("Status", r["status"]), ("Started", f"{r['started_at']} by {r['started_by']}"),
                 ("Exceptions shown", "new and open" if state.upper() == "ACTIVE" else state)]
        return _xlsx(rows, about, f"GL_audit_exceptions_run_{run_id}_{r['ledger_id']}_{r['period_name']}.xlsx")

    @app.get("/api/exceptions")
    def exception_list(ledger_id: Optional[int] = None, period_name: Optional[str] = None, run: Optional[str] = None,
                       check_code: Optional[str] = None, state: str = "ACTIVE", flag: Optional[str] = None,
                       limit: int = 5000):
        runs = _pick_runs(ledger_id, period_name, run)
        names = _ledger_names()
        for r in runs:
            r["ledger_name"] = names.get(r["ledger_id"])
        rows = _exceptions([int(r["run_id"]) for r in runs], check_code or None, state, flag, max(1, min(limit, 20000)))
        return {"runs": runs, "exceptions": rows, "count": len(rows),
                "filters": {"ledger_id": ledger_id, "period_name": period_name, "run": run or "latest",
                            "check_code": check_code, "state": state, "flag": flag}}

    @app.get("/api/exceptions/filters")
    def exception_filters():
        names = _ledger_names()
        runs = _rows(f"SELECT {RUN_COLS} FROM {T('RAC_GL_AUDIT_RUNS')} ORDER BY run_id DESC", {}, 300)
        lp: Dict[Any, List[str]] = {}
        for r in runs:
            r["ledger_name"] = names.get(r["ledger_id"])
            ps = lp.setdefault(r["ledger_id"], [])
            if r["period_name"] not in ps:
                ps.append(r["period_name"])
        ledgers = [{"ledger_id": k, "name": names.get(k) or str(k), "periods": v} for k, v in lp.items()]
        checks = _rows(f"SELECT check_code, name, status FROM {T('RAC_GL_AUDIT_CHECKS')}")
        checks.sort(key=lambda c: config_loader._check_sort(c["check_code"]))
        return {"ledgers": ledgers, "runs": runs, "checks": checks}

    @app.get("/api/exceptions/export.xlsx")
    def exception_export(ledger_id: Optional[int] = None, period_name: Optional[str] = None, run: Optional[str] = None,
                         check_code: Optional[str] = None, state: str = "ACTIVE", flag: Optional[str] = None):
        runs = _pick_runs(ledger_id, period_name, run)
        rows = _exceptions([int(r["run_id"]) for r in runs], check_code or None, state, flag)
        names = _ledger_names()
        about = [("Runs", ", ".join(str(r["run_id"]) for r in runs) or "none"),
                 ("Ledger", f"{names.get(ledger_id) or ''} ({ledger_id})" if ledger_id is not None else "all"),
                 ("Period", period_name or "all"), ("Run filter", run or "latest run per ledger and period"),
                 ("Check", check_code or "all"), ("Exceptions shown", "new and open" if state.upper() == "ACTIVE" else state),
                 ("Answer filter", flag or "any")]
        tag = (f"run_{runs[0]['run_id']}" if len(runs) == 1 else f"{len(runs)}_runs")
        return _xlsx(rows, about, f"GL_audit_exceptions_{tag}{'_' + period_name if period_name else ''}.xlsx")

    @app.get("/api/exceptions/{exception_id}")
    def exception(exception_id: int):
        e = _rows(f"""
SELECT e.*, c.name AS check_name, c.description AS check_description, c.why_it_matters, c.severity,
       c.cause_hints, c.allowed_fixes, c.tolerance, t.name AS type_name, t.finds
FROM   {T('RAC_GL_AUDIT_EXCEPTIONS')} e
JOIN   {T('RAC_GL_AUDIT_CHECKS')} c ON c.check_code = e.check_code
JOIN   {T('RAC_GL_AUDIT_CHECK_TYPES')} t ON t.type_code = e.type_code
WHERE  e.exception_id = :id""", {"id": exception_id}, 1)
        if not e:
            raise HTTPException(404, f"Exception {exception_id} not found")
        e = accounts.fill([e[0]])[0]
        e["row"] = _json(e.pop("row_json"), {})
        ev = _rows(f"SELECT * FROM {T('RAC_GL_AUDIT_EVIDENCE')} WHERE exception_id = :id ORDER BY evidence_id",
                   {"id": exception_id})
        for x in ev:
            x["rows"] = _json(x.pop("rows_json"), [])
            x["summary"] = _json(x.pop("summary_json"), {})
        names = {r["evidence_code"]: r["name"] for r in _rows(
            f"SELECT evidence_code, name FROM {T('RAC_GL_AUDIT_EVIDENCE_QUERIES')}")}
        for x in ev:
            x["name"] = names.get(x["evidence_code"], x.get("reason") or x["evidence_code"])
        sig = _rows(f"""
SELECT r.signal_code, s.name, r.result_value, r.result_amount, r.ref_text, r.detail_json, r.creation_date
FROM   {T('RAC_GL_AUDIT_SIGNAL_RESULTS')} r LEFT JOIN {T('RAC_GL_AUDIT_SIGNALS')} s ON s.signal_code = r.signal_code
WHERE  r.exception_id = :id ORDER BY r.result_id""", {"id": exception_id})
        for s in sig:
            s["detail"] = _json(s.pop("detail_json"), None)
        ans = _rows(f"SELECT * FROM {T('RAC_GL_AUDIT_AI_ANSWERS')} WHERE exception_id = :id ORDER BY attempt_no",
                    {"id": exception_id})
        for a in ans:
            for k in ("causes_json", "fixes_json", "claims_json", "claims_failed_json"):
                a[k[:-5]] = _json(a.pop(k), [])
        hist = _rows(f"""
SELECT e.exception_id, e.run_id, r.started_at, e.amount, e.run_state
FROM   {T('RAC_GL_AUDIT_EXCEPTIONS')} e JOIN {T('RAC_GL_AUDIT_RUNS')} r ON r.run_id = e.run_id
WHERE  e.check_code = :c AND e.exception_key = :k AND e.ledger_id = :l AND e.period_name = :p
ORDER  BY e.run_id DESC""", {"c": e["check_code"], "k": e["exception_key"], "l": e["ledger_id"], "p": e["period_name"]}, 20)
        causes = {r["cause_code"]: r["name"] for r in _rows(f"SELECT cause_code, name FROM {T('RAC_GL_AUDIT_CAUSES')}")}
        fixes = {r["fix_code"]: r["name"] for r in _rows(f"SELECT fix_code, name FROM {T('RAC_GL_AUDIT_FIX_TYPES')}")}
        run = _rows(f"SELECT {RUN_COLS}, config_snapshot_json FROM {T('RAC_GL_AUDIT_RUNS')} WHERE run_id = :r",
                    {"r": e["run_id"]}, 1)
        run = run[0] if run else {}
        snap = _json(run.pop("config_snapshot_json", None), {}) or {}
        run["ledger_name"] = _ledger_names().get(e["ledger_id"])
        run["checks_in_run"] = len(snap.get("checks") or [])
        reused = (snap.get("reused_from") or {}).get(str(exception_id))
        e["reversal_journal"] = bool(e.get("je_header_id")) and bool(_rev("e.je_header_id")) and bool(
            reversals.flagged([e["je_header_id"]]))
        try:
            e["je_name"] = (_rows("SELECT name FROM gl_je_headers WHERE je_header_id = :h", {"h": e["je_header_id"]}, 1)
                            or [{}])[0].get("name") if e.get("je_header_id") else None
        except Exception:  # noqa: BLE001
            e["je_name"] = None
        other = []
        try:
            other = _rows(f"""
SELECT e.period_name, e.run_id, e.amount, e.run_state
FROM   {T('RAC_GL_AUDIT_EXCEPTIONS')} e
WHERE  e.check_code = :c AND e.exception_key = :k AND e.ledger_id = :l AND e.period_name <> :p
AND    e.run_id IN (SELECT MAX(run_id) FROM {T('RAC_GL_AUDIT_RUNS')}
                    WHERE ledger_id = :l AND status IN ('COMPLETE', 'PARTIAL') GROUP BY period_name)
ORDER  BY e.run_id DESC""", {"c": e["check_code"], "k": e["exception_key"], "l": e["ledger_id"], "p": e["period_name"]}, 12)
        except Exception:  # noqa: BLE001
            pass
        prior = None
        try:
            names = [x["period_name"] for x in periods.periods(e["ledger_id"])]
            i = names.index(e["period_name"]) if e["period_name"] in names else -1
            if i > 0:
                pn = names[i - 1]
                ran = _rows(f"SELECT MAX(run_id) AS run_id FROM {T('RAC_GL_AUDIT_RUNS')} WHERE ledger_id = :l "
                            f"AND period_name = :p AND status IN ('COMPLETE', 'PARTIAL')",
                            {"l": e["ledger_id"], "p": pn}, 1)
                prior = {"period_name": pn, "run_id": (ran[0].get("run_id") if ran else None),
                         "found": next((o for o in other if o["period_name"] == pn), None)}
        except Exception:  # noqa: BLE001
            prior = None
        try:
            trace = _trace(e, ev, sig, ans, reused)
        except Exception as x:  # noqa: BLE001
            trace = [{"time": "", "kind": "bad", "text": f"trace not available: {x}"}]
        return {"exception": e, "evidence": ev, "signals": sig, "answers": ans, "history": hist,
                "cause_names": causes, "fix_names": fixes, "run": run, "trace": trace, "reused_from": reused,
                "other_periods": other, "prior_period": prior,
                "trace_id": next((a.get("trace_id") for a in reversed(ans) if a.get("trace_id")), None)}

    @app.post("/api/chat")
    def chat(body: ChatIn):
        from gl_check_runner_agent.agent import invoke_agent
        return invoke_agent(body.message, body.thread_id, body.user_name)

    @app.post("/api/cache/clear")
    def clear_cache():
        config_loader.clear_cache()
        return {"ok": True}

    dist = settings.ROOT_DIR / "ui" / "dist"
    if (dist / "index.html").exists():
        app.mount("/assets", StaticFiles(directory=dist / "assets"), name="assets")

        @app.get("/")
        def index():
            return FileResponse(dist / "index.html")

    return app
