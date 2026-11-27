"""
Entry point of the GL Audit Check Runner (level-2 agent).

Platform mode (stdin is piped JSON) -> one JSON answer on stdout:
    echo '{"ledger_id": 2021, "period_name": "OCT-26", "trigger_type": "ASSISTANT", "started_by": "LPARK"}' | python main.py
    echo '{"query": "run CHK-06 for US Primary OCT-26"}' | python main.py

Local use (run from agents/gl_check_runner_agent):
    python main.py --run <ledger_id|name> <period> [CHK-01 CHK-02 ...] [--trigger SCHEDULE] [--user NAME]
    python main.py --serve              Run now app + REST API on http://localhost:API_PORT (default 8001)
    python main.py --check-setup        logins, setup tables, active checks, signal functions, AI model
    python main.py --demo ...           any of the above on the built-in SQLite demo (no Oracle, no AI keys)
    python main.py --demo-reset         delete the demo files (rebuilt on next use)
"""

import json
import os
import sys
import uuid
from pathlib import Path

_HERE = Path(__file__).resolve().parent
if str(_HERE.parent) not in sys.path:
    sys.path.insert(0, str(_HERE.parent))
if "--demo" in sys.argv:
    os.environ["DEMO_MODE"] = "true"
    sys.argv.remove("--demo")

import gl_check_runner_agent as settings  # noqa: E402


def _opt(argv, name, default=None):
    if name in argv:
        i = argv.index(name)
        val = argv[i + 1] if i + 1 < len(argv) else default
        del argv[i:i + 2]
        return val
    return default


def platform_mode(raw: str):
    from gl_check_runner_agent.agent import invoke_agent
    try:
        data = json.loads(raw)
    except json.JSONDecodeError:
        data = {"query": raw}
    tid = data.get("thread_id") or data.get("session_id") or str(uuid.uuid4())
    try:
        out = invoke_agent(data, tid, data.get("user_name") or data.get("user"))
    except Exception as e:  # noqa: BLE001
        out = {"Response": f"The Check Runner could not run: {e}", "Captions": "", "FollowUpQuestions": [],
               "RunId": None, "Status": "FAILED"}
    print(json.dumps({"content": out["Response"], "query_from_agent": False, "thread_id": tid, "token_usage": [],
                      **out}, default=str), flush=True)


def run_once(argv):
    from gl_check_runner_agent import check_runner
    from gl_check_runner_agent.agent import fmt_run
    from gl_check_runner_agent.tools import events, periods
    trig = (_opt(argv, "--trigger", "RUN_NOW") or "RUN_NOW").upper()
    user = (_opt(argv, "--user", settings.DEFAULT_USER) or settings.DEFAULT_USER).upper()
    if len(argv) < 2:
        print("usage: --run <ledger_id|ledger name> <period> [CHK-01 ...] [--trigger SCHEDULE] [--user NAME]")
        return 2
    led = argv[0]
    if not led.isdigit():
        match = [l for l in periods.ledgers() if str(l["name"]).lower() == led.lower()]
        if not match:
            print(f"Ledger '{led}' not found")
            return 2
        led = match[0]["ledger_id"]
    events.add_listener(lambda rid, ev: print(f"  · [{ev['node']}] {ev['message'][:170]}"))
    s = check_runner.run_checks(int(led), argv[1], trig, user, [c.upper() for c in argv[2:]] or None)
    print("\n" + fmt_run(s))
    return 0 if s.get("status") in ("COMPLETE", "PARTIAL") else 1


def check_setup():
    from gl_check_runner_agent import model
    from gl_check_runner_agent.tools import config_loader, db, periods, signals
    ok = True
    print(f"1) GLAUDIT_RO read ({db.backend()})")
    h = db.health()
    ok &= bool(h.get("ok"))
    print("  ", json.dumps(h, default=str))
    print("\n2) GLAUDIT_WRITER")
    try:
        from gl_check_runner_agent.tools import writer
        with writer.transaction() as tx:
            print("   sequence RAC_GL_AUDIT_AUDIT_LOG_S ok:", bool(tx.ids("RAC_GL_AUDIT_AUDIT_LOG_S", 1)))
    except Exception as e:  # noqa: BLE001
        ok = False
        print("   ERROR", str(e)[:300])
    print(f"\n3) Setup tables ({settings.AUDIT_SCHEMA or 'no schema prefix: CURRENT_SCHEMA'}) and configuration")
    try:
        cfg, key, _ = config_loader.load(force=True)
        print(f"   fingerprint {cfg.fingerprint}; SQL statuses allowed: "
              f"{'APPROVED + IN_TEST' if cfg.allow_in_test else 'APPROVED only'}")
        print(f"   {len(cfg.checks)} ACTIVE checks; {len(cfg.variants)} runnable type variants; "
              f"{len(cfg.evidence_variants)} runnable evidence variants; {len(signals.REGISTRY)} signal functions")
        for code in sorted(cfg.checks, key=config_loader._check_sort):
            c = cfg.checks[code]
            v = cfg.variant_of(c)
            p = cfg.problems.get(code)
            print(f"   {'[OK]  ' if not p else '[STOP]'} {code:7} {c['type_code']}/{c['variant_key']:10} "
                  f"rev {v['revision_no'] if v else '-'} {v['status'] if v else '':9} {p or ''}")
            ok &= not p
        print("   parameters:", {k: cfg.p(k) for k in ("PARALLEL_CHECKS", "PARALLEL_AI_CALLS", "QUERY_TIMEOUT_SECONDS",
                                                       "EVIDENCE_ROW_CAP", "RERUN_SKIP_UNCHANGED", "AI_MODEL")})
        led = periods.ledgers()
        print(f"   ledgers visible: {len(led)}" + (f" (e.g. {led[0]['ledger_id']} {led[0]['name']})" if led else ""))
    except Exception as e:  # noqa: BLE001
        ok = False
        print("   ERROR", str(e)[:500])
    print("\n4) AI model (Investigator)")
    print("  ", json.dumps(model.test_llm(), default=str))
    print("\nSETUP OK" if ok else "\nSETUP NEEDS ATTENTION")
    return 0 if ok else 1


def main(argv):
    cmd = argv[1] if len(argv) > 1 else ""
    if not cmd and not sys.stdin.isatty():
        raw = sys.stdin.read().strip()
        if raw:
            platform_mode(raw)
            return 0
    if cmd == "--serve":
        import uvicorn
        from gl_check_runner_agent.api import create_app
        print(f"→ http://localhost:{settings.API_PORT}" + ("  (DEMO data)" if settings.DEMO_MODE else ""))
        uvicorn.run(create_app(), host=settings.API_HOST, port=settings.API_PORT)
        return 0
    if cmd == "--run":
        return run_once(argv[2:])
    if cmd == "--check-setup":
        return check_setup()
    if cmd == "--demo-reset":
        from gl_check_runner_agent.tools import demo_setup
        demo_setup.reset_demo()
        print("demo data removed; it is rebuilt on the next --demo command")
        return 0
    print(__doc__)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv) or 0)
