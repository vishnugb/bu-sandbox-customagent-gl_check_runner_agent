"""
Step 2 — load configuration ONCE per run.

Reads the 16 setup tables with one query each (GLAUDIT_RO) into a Config object, validates it
(every SIGNALS.PYTHON_FUNCTION must be registered — the run fails at the start, not halfway), and
caches it in memory by a fingerprint of the setup tables, so the next run with unchanged setup
does not read them again. RAC_GL_AUDIT_SEGMENT_MAP is not read: the stored SQL already uses the
right SEGMENTn columns. RAC_GL_AUDIT_SHAPE_EVIDENCE is not read: it is only the template for new
check types; the evidence list comes from RAC_GL_AUDIT_TYPE_EVIDENCE.
"""

from __future__ import annotations

import hashlib
import json
import logging
import threading
import time
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional, Tuple

import gl_check_runner_agent as settings
from gl_check_runner_agent.tools import db

logger = logging.getLogger(__name__)


class ConfigError(RuntimeError):
    pass


SETUP_TABLES = [
    "RAC_GL_AUDIT_CHECKS", "RAC_GL_AUDIT_CHECK_SCOPE", "RAC_GL_AUDIT_CHECK_TYPES", "RAC_GL_AUDIT_TYPE_VARIANTS",
    "RAC_GL_AUDIT_TYPE_SETTINGS", "RAC_GL_AUDIT_SHAPES", "RAC_GL_AUDIT_FAMILIES", "RAC_GL_AUDIT_TYPE_EVIDENCE",
    "RAC_GL_AUDIT_EVIDENCE_QUERIES", "RAC_GL_AUDIT_EVIDENCE_VARIANTS", "RAC_GL_AUDIT_SHAPE_SIGNALS",
    "RAC_GL_AUDIT_SIGNALS", "RAC_GL_AUDIT_SIGNAL_EVIDENCE", "RAC_GL_AUDIT_CAUSES", "RAC_GL_AUDIT_FIX_TYPES",
    "RAC_GL_AUDIT_PARAMETERS", "RAC_GL_AUDIT_APPROVED_OBJECTS",
]

# Columns that hold values, not identity: never part of EXCEPTION_KEY (see build_key)
MEASURE_COLUMNS = {"exception_amount", "subledger_total", "gl_total", "status", "item_date"}


def _csv(v: Optional[str]) -> List[str]:
    return [x.strip() for x in str(v or "").split(",") if x.strip()]


@dataclass
class Config:
    fingerprint: str
    allow_in_test: bool
    loaded_at: float
    params: Dict[str, str]
    checks: Dict[str, Dict[str, Any]]                       # ACTIVE checks only
    check_types: Dict[str, Dict[str, Any]]
    shapes: Dict[str, Dict[str, Any]]
    families: Dict[str, Dict[str, Any]]
    variants: Dict[Tuple[str, str], Dict[str, Any]]         # (type, variant) -> runnable revision
    type_settings: Dict[str, List[Dict[str, Any]]]
    type_evidence: Dict[Tuple[str, str], List[Dict[str, Any]]]
    evidence_queries: Dict[str, Dict[str, Any]]
    evidence_variants: Dict[Tuple[str, str], Dict[str, Any]]
    shape_signals: Dict[str, List[str]]
    signals: Dict[str, Dict[str, Any]]
    signal_evidence: Dict[str, List[str]]
    causes: Dict[str, Dict[str, Any]]                       # ACTIVE
    fixes: Dict[str, Dict[str, Any]]                        # ACTIVE
    approved_objects: Dict[str, Dict[str, Any]]
    ledger_scope: Dict[str, List[Dict[str, Any]]]
    problems: Dict[str, str] = field(default_factory=dict)  # check_code -> why it cannot run

    # ── parameters ──────────────────────────────────────────────────────────
    def p(self, key: str) -> str:
        return str(self.params.get(key, settings.PARAM_DEFAULTS.get(key, "")))

    def pi(self, key: str) -> int:
        try:
            return int(float(self.p(key)))
        except ValueError:
            return int(float(settings.PARAM_DEFAULTS.get(key, "0") or 0))

    def pf(self, key: str) -> float:
        try:
            return float(self.p(key))
        except ValueError:
            return float(settings.PARAM_DEFAULTS.get(key, "0") or 0)

    # ── lookups ─────────────────────────────────────────────────────────────
    def check_type(self, check: Dict[str, Any]) -> Dict[str, Any]:
        return self.check_types[check["type_code"]]

    def shape_of(self, check: Dict[str, Any]) -> str:
        return self.check_type(check)["shape_code"]

    def variant_of(self, check: Dict[str, Any]) -> Optional[Dict[str, Any]]:
        return self.variants.get((check["type_code"], check["variant_key"]))

    def key_columns(self, shape: str) -> List[str]:
        return self.shapes[shape]["key_columns_list"]

    def evidence_list(self, check: Dict[str, Any]) -> List[Dict[str, Any]]:
        return self.type_evidence.get((check["type_code"], check["variant_key"]), [])

    def runnable_checks(self, ledger_id: int, codes: Optional[List[str]] = None) -> Tuple[List[str], Dict[str, str]]:
        """ACTIVE checks for this ledger (LEDGER scope rows), optionally limited to `codes`."""
        wanted = [c.strip().upper() for c in (codes or []) if c and c.strip()]
        skipped: Dict[str, str] = {}
        out: List[str] = []
        for code in sorted(self.checks, key=_check_sort):
            if wanted and code not in wanted:
                continue
            scope = self.ledger_scope.get(code) or []
            inc = [s for s in scope if s["include_flag"] == "Y"]
            exc = [s for s in scope if s["include_flag"] == "N"]
            lid = str(ledger_id)
            if inc and not any(_between(lid, s) for s in inc):
                skipped[code] = "ledger not in the check's LEDGER scope"
                continue
            if any(_between(lid, s) for s in exc):
                skipped[code] = "ledger excluded by the check's LEDGER scope"
                continue
            out.append(code)
        for code in wanted:
            if code not in self.checks:
                skipped[code] = "not an ACTIVE check"
        return out, skipped

    def snapshot(self, codes: List[str]) -> Dict[str, Any]:
        """What RUNS.CONFIG_SNAPSHOT_JSON keeps so the run can be repeated exactly."""
        checks = []
        for code in codes:
            c = self.checks[code]
            v = self.variant_of(c)
            ev = []
            for e in self.evidence_list(c):
                evv = self.evidence_variants.get((e["evidence_code"], e["evidence_variant"]))
                ev.append({"code": e["evidence_code"], "variant": e["evidence_variant"],
                           "revision": evv["revision_no"] if evv else None,
                           "status": evv["status"] if evv else "NOT_RUNNABLE"})
            checks.append({"check_code": code, "type_code": c["type_code"], "variant_key": c["variant_key"],
                           "revision_no": v["revision_no"] if v else None, "sql_status": v["status"] if v else None,
                           "tolerance": c.get("tolerance"), "settings_json": c.get("settings_json"),
                           "evidence": ev, "problem": self.problems.get(code)})
        return {"config_fingerprint": self.fingerprint,
                "sql_statuses_allowed": ["APPROVED", "IN_TEST"] if self.allow_in_test else ["APPROVED"],
                "parameters": self.params, "checks": checks,
                "signals": {k: {"function": s["python_function"], "params": s["params"], "rule": s.get("rule")}
                            for k, s in self.signals.items()}}


def _between(v: str, s: Dict[str, Any]) -> bool:
    a, b = str(s.get("value_from") or ""), str(s.get("value_to") or s.get("value_from") or "")
    try:
        return float(a) <= float(v) <= float(b)
    except ValueError:
        return a <= v <= b


def _check_sort(code: str):
    digits = "".join(ch for ch in code if ch.isdigit())
    return (int(digits) if digits else 9999, code)


# ============================================================================
# Loading
# ============================================================================

_cache: Dict[str, Config] = {}
_cache_lock = threading.Lock()


def _q(sql: str, binds: Optional[Dict[str, Any]] = None) -> List[Dict[str, Any]]:
    return db.ro_rows(sql, binds or {}, max_rows=200000, timeout_sec=120)


def fingerprint() -> str:
    """One query: row count and last change of every setup table."""
    parts = [f"SELECT '{t}' AS t, COUNT(*) AS n, MAX(LAST_UPDATE_DATE) AS d FROM {db.T(t)}"
             for t in SETUP_TABLES if t != "RAC_GL_AUDIT_APPROVED_OBJECTS"]
    parts.append(f"SELECT 'RAC_GL_AUDIT_APPROVED_OBJECTS' AS t, COUNT(*) AS n, MAX(LAST_UPDATE_DATE) AS d "
                 f"FROM {db.T('RAC_GL_AUDIT_APPROVED_OBJECTS')}")
    rows = _q(" UNION ALL ".join(parts))
    raw = json.dumps(sorted((r["t"], r["n"], str(r["d"])) for r in rows))
    return hashlib.sha256(raw.encode()).hexdigest()[:16]


def _latest_runnable(table: str, keys: str, cols: str, allow_in_test: bool) -> List[Dict[str, Any]]:
    return _q(f"""
SELECT * FROM (
  SELECT {cols}, ROW_NUMBER() OVER (PARTITION BY {keys} ORDER BY v.REVISION_NO DESC) AS rn
  FROM   {db.T(table)} v
  WHERE  v.STATUS = 'APPROVED' OR (:allow_in_test = 'Y' AND v.STATUS = 'IN_TEST')
) WHERE rn = 1""", {"allow_in_test": "Y" if allow_in_test else "N"})


def load(allow_in_test: Optional[bool] = None, force: bool = False) -> Tuple[Config, str, bool]:
    """-> (config, config_key, from_cache). Raises ConfigError when the run must not start."""
    allow = settings.ALLOW_IN_TEST_SQL if allow_in_test is None else allow_in_test
    fp = fingerprint()
    key = f"{fp}:{'T' if allow else 'A'}"
    with _cache_lock:
        hit = _cache.get(key)
    if hit and not force:
        return hit, key, True
    cfg = _build(fp, allow)
    with _cache_lock:
        _cache.clear()                    # one live config is enough; older fingerprints are stale
        _cache[key] = cfg
    return cfg, key, False


def get(config_key: str) -> Config:
    with _cache_lock:
        cfg = _cache.get(config_key)
    if cfg is None:
        raise ConfigError(f"Config {config_key} is no longer cached")
    return cfg


def clear_cache():
    with _cache_lock:
        _cache.clear()


def _build(fp: str, allow: bool) -> Config:
    t0 = time.time()
    S = db.T
    params = {r["param_key"]: str(r["param_value"]) for r in _q(f"SELECT PARAM_KEY, PARAM_VALUE FROM {S('RAC_GL_AUDIT_PARAMETERS')}")}
    checks = {r["check_code"]: r for r in _q(
        f"SELECT CHECK_CODE, NAME, TYPE_CODE, VARIANT_KEY, AREA, DESCRIPTION, WHY_IT_MATTERS, OWNER, STATUS, "
        f"SETTINGS_JSON, TOLERANCE, REVIEW_THRESHOLD, SEVERITY, CAUSE_HINTS, ALLOWED_FIXES "
        f"FROM {S('RAC_GL_AUDIT_CHECKS')} WHERE STATUS = 'ACTIVE'")}
    scope_rows = _q(f"SELECT CHECK_CODE, LINE_NO, INCLUDE_FLAG, VALUE_FROM, VALUE_TO FROM {S('RAC_GL_AUDIT_CHECK_SCOPE')} "
                    f"WHERE SCOPE_KIND = 'LEDGER'")
    types = {r["type_code"]: r for r in _q(
        f"SELECT TYPE_CODE, NAME, FAMILY_CODE, SHAPE_CODE, FINDS, DEFAULT_VARIANT, STATUS FROM {S('RAC_GL_AUDIT_CHECK_TYPES')}")}
    variants = {(r["type_code"], r["variant_key"]): r for r in _latest_runnable(
        "RAC_GL_AUDIT_TYPE_VARIANTS", "v.TYPE_CODE, v.VARIANT_KEY",
        "v.TYPE_CODE, v.VARIANT_KEY, v.REVISION_NO, v.NAME, v.SUBLEDGER, v.MEASURE, v.SQL_TEXT, v.BINDS, "
        "v.ROW_CAP, v.TIMEOUT_SECONDS, v.STATUS", allow)}
    tsettings: Dict[str, List[Dict[str, Any]]] = {}
    for r in _q(f"SELECT TYPE_CODE, SETTING_KEY, REQUIRED_FLAG, DEFAULT_VALUE, INPUT_TYPE FROM {S('RAC_GL_AUDIT_TYPE_SETTINGS')}"):
        tsettings.setdefault(r["type_code"], []).append(r)
    shapes = {}
    for r in _q(f"SELECT SHAPE_CODE, NAME, UNIT_DESC, KEY_COLUMNS FROM {S('RAC_GL_AUDIT_SHAPES')}"):
        r["key_columns_list"] = [c.lower() for c in _csv(r["key_columns"])]
        shapes[r["shape_code"]] = r
    families = {r["family_code"]: r for r in _q(f"SELECT FAMILY_CODE, NAME FROM {S('RAC_GL_AUDIT_FAMILIES')}")}
    tev: Dict[Tuple[str, str], List[Dict[str, Any]]] = {}
    for r in _q(f"SELECT TYPE_CODE, VARIANT_KEY, EVIDENCE_CODE, EVIDENCE_VARIANT, SEQ FROM {S('RAC_GL_AUDIT_TYPE_EVIDENCE')} "
                f"ORDER BY TYPE_CODE, VARIANT_KEY, SEQ"):
        tev.setdefault((r["type_code"], r["variant_key"]), []).append(r)
    evq = {r["evidence_code"]: r for r in _q(
        f"SELECT EVIDENCE_CODE, NAME, DESCRIPTION, SHAPES, ROW_CAP, SUMMARY_RULE, STATUS FROM {S('RAC_GL_AUDIT_EVIDENCE_QUERIES')}")}
    evv = {(r["evidence_code"], r["variant_key"]): r for r in _latest_runnable(
        "RAC_GL_AUDIT_EVIDENCE_VARIANTS", "v.EVIDENCE_CODE, v.VARIANT_KEY",
        "v.EVIDENCE_CODE, v.VARIANT_KEY, v.REVISION_NO, v.NAME, v.SQL_TEXT, v.BINDS, v.STATUS", allow)}
    shape_signals: Dict[str, List[str]] = {}
    for r in _q(f"SELECT SHAPE_CODE, SIGNAL_CODE, SEQ FROM {S('RAC_GL_AUDIT_SHAPE_SIGNALS')} ORDER BY SHAPE_CODE, SEQ"):
        shape_signals.setdefault(r["shape_code"], []).append(r["signal_code"])
    signals = {}
    sig_cols = "SIGNAL_CODE, NAME, RULE_TEXT, SHAPES, PYTHON_FUNCTION, DEFAULT_PARAMS_JSON, STATUS"
    try:                                   # RULE_JSON is added by sql/13_signal_rules.sql
        sig_rows = _q(f"SELECT {sig_cols}, RULE_JSON FROM {S('RAC_GL_AUDIT_SIGNALS')} WHERE STATUS = 'ACTIVE'")
    except Exception:  # noqa: BLE001  (column not added yet: every signal is a Python function)
        sig_rows = _q(f"SELECT {sig_cols} FROM {S('RAC_GL_AUDIT_SIGNALS')} WHERE STATUS = 'ACTIVE'")
    for r in sig_rows:
        try:
            r["params"] = json.loads(r["default_params_json"] or "{}")
        except ValueError:
            raise ConfigError(f"Signal {r['signal_code']}: DEFAULT_PARAMS_JSON is not valid JSON")
        try:
            rj = r.get("rule_json")
            rj = rj.read() if hasattr(rj, "read") else rj          # in case the column is a CLOB
            r["rule"] = json.loads(rj) if rj else None
        except ValueError:
            raise ConfigError(f"Signal {r['signal_code']}: RULE_JSON is not valid JSON")
        signals[r["signal_code"]] = r
    sig_ev: Dict[str, List[str]] = {}
    for r in _q(f"SELECT SIGNAL_CODE, EVIDENCE_CODE FROM {S('RAC_GL_AUDIT_SIGNAL_EVIDENCE')}"):
        sig_ev.setdefault(r["signal_code"], []).append(r["evidence_code"])
    causes = {r["cause_code"]: r for r in _q(
        f"SELECT CAUSE_CODE, NAME, DEFAULT_FIX_CODE, TYPICAL_SHAPES FROM {S('RAC_GL_AUDIT_CAUSES')} WHERE STATUS = 'ACTIVE'")}
    fixes = {r["fix_code"]: r for r in _q(
        f"SELECT FIX_CODE, NAME, DESCRIPTION, JOURNAL_NEEDED, APPLIES_TO FROM {S('RAC_GL_AUDIT_FIX_TYPES')} WHERE STATUS = 'ACTIVE'")}
    objects = {r["object_name"].upper(): r for r in _q(
        f"SELECT OBJECT_NAME, AREA, PURPOSE, ASK_GL_ALLOWED, LEDGER_COLUMN FROM {S('RAC_GL_AUDIT_APPROVED_OBJECTS')}")}
    ledger_scope: Dict[str, List[Dict[str, Any]]] = {}
    for r in scope_rows:
        ledger_scope.setdefault(r["check_code"], []).append(r)

    cfg = Config(fingerprint=fp, allow_in_test=allow, loaded_at=time.time(), params=params, checks=checks,
                 check_types=types, shapes=shapes, families=families, variants=variants, type_settings=tsettings,
                 type_evidence=tev, evidence_queries=evq, evidence_variants=evv, shape_signals=shape_signals,
                 signals=signals, signal_evidence=sig_ev, causes=causes, fixes=fixes, approved_objects=objects,
                 ledger_scope=ledger_scope)
    _validate(cfg)
    logger.info("config %s loaded in %.2fs: %d active checks", fp, time.time() - t0, len(checks))
    return cfg


def _validate(cfg: Config):
    from gl_check_runner_agent.tools import signals as sig
    missing = [f"{c} -> {s['python_function']}" for c, s in cfg.signals.items()
               if s["python_function"] not in sig.REGISTRY]
    if missing:
        raise ConfigError("Signal functions not registered in the Check Runner: " + ", ".join(missing))
    bad_rules = []
    for c, s in cfg.signals.items():
        if s["python_function"] == "generic_rule":
            errs = sig.validate_rule(s.get("rule")) if s.get("rule") else ["RULE_JSON is empty"]
            bad_rules += [f"{c}: {e}" for e in errs]
    if bad_rules:
        raise ConfigError("Signal rules in RAC_GL_AUDIT_SIGNALS.RULE_JSON are not valid: " + "; ".join(bad_rules))

    for code, c in cfg.checks.items():
        t = cfg.check_types.get(c["type_code"])
        if not t or t["status"] != "ACTIVE":
            cfg.problems[code] = f"check type {c['type_code']} is missing or RETIRED"
            continue
        v = cfg.variant_of(c)
        if not v:
            allowed = "APPROVED or IN_TEST" if cfg.allow_in_test else "APPROVED"
            cfg.problems[code] = f"no {allowed} SQL revision for {c['type_code']}/{c['variant_key']}"
            continue
        try:
            s = json.loads(c.get("settings_json") or "{}")
            if not isinstance(s, dict):
                raise ValueError("not an object")
        except ValueError as e:
            cfg.problems[code] = f"SETTINGS_JSON is not valid JSON ({e})"
            continue
        c["settings"] = s
        c["allowed_fixes_list"] = [f for f in _csv(c.get("allowed_fixes")) if f in cfg.fixes]
        c["cause_hints_list"] = _csv(c.get("cause_hints"))
        try:
            c["tolerance_num"] = float(c["tolerance"]) if c.get("tolerance") is not None else 0.0
        except (TypeError, ValueError):
            c["tolerance_num"] = 0.0
