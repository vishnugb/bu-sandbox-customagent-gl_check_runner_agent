"""
Database access for the Check Runner — two logins, strictly separated.

  ro      GLAUDIT_RO        EBS reads, setup-table reads, run-history reads. SELECT / WITH only.
  writer  GLAUDIT_WRITER    INSERT / UPDATE into the RAC_GL_AUDIT_* run tables. Used only by
                            plain Python nodes (tools/writer.py). The investigate node never sees it.

Oracle (python-oracledb):
  * one pool per login: GLAUDIT_RO about PARALLEL_CHECKS + 2 sessions (sample 12), writer 2-4
  * cursor.arraysize = cursor.prefetchrows = 1000 (2,000 rows = 2 round trips, not 20)
  * connection.call_timeout per query (QUERY_TIMEOUT_SECONDS) so a slow check fails on its own
  * always bind, never paste values; only the binds a statement uses are passed (ORA-01036)

No schema prefix: both logins get CURRENT_SCHEMA = ORACLE_CURRENT_SCHEMA (default APPS), so unqualified
EBS and RAC_GL_AUDIT_* names resolve; AUDIT_SCHEMA (optional) prefixes the agent's own RAC_GL_AUDIT_* SQL.

SQLite (DEMO_MODE=true): data/demo_ebs.sqlite (EBS copy) + data/demo_audit.sqlite attached (SQLite finds
unqualified names in attached files). Oracle SQL is translated with sqlglot. EBS dates are stored as Julian day numbers so the
stored SQL's date arithmetic (date + n) works unchanged; they come back as ISO text.
"""

from __future__ import annotations

import datetime as _dt
import decimal
import logging
import os
import re
import sqlite3
import threading
import time
from contextlib import contextmanager
from typing import Any, Dict, List, Optional, Tuple

import gl_check_runner_agent as settings

logger = logging.getLogger(__name__)


class DBError(RuntimeError):
    pass


def _env(name: str, default: str = "") -> str:
    return os.getenv(name, default).strip().strip("'\"")


# ============================================================================
# Guards and binds
# ============================================================================

_WRITE_WORDS = re.compile(r"\b(INSERT|UPDATE|DELETE|MERGE|DROP|TRUNCATE|ALTER|CREATE|GRANT|REVOKE|EXECUTE|"
                          r"BEGIN|DECLARE|CALL|COMMIT|ROLLBACK|LOCK|RENAME|DBMS_\w+|UTL_\w+)\b", re.I)
_BIND_RE = re.compile(r"(?<![:\w]):([A-Za-z_][A-Za-z0-9_]*)")


def strip_literals(sql: str) -> str:
    s = re.sub(r"'(?:[^']|'')*'", "''", sql or "")
    s = re.sub(r"--[^\n]*", " ", s)
    return re.sub(r"/\*.*?\*/", " ", s, flags=re.S)


def read_only_problem(sql: str) -> Optional[str]:
    s = strip_literals(sql).strip().rstrip(";").strip()
    if not s:
        return "Empty SQL"
    if ";" in s:
        return "Only one statement is allowed"
    first = s.split(None, 1)[0].upper()
    if first not in ("SELECT", "WITH"):
        return f"Only SELECT or WITH is allowed (got {first})"
    m = _WRITE_WORDS.search(s)
    if m:
        return f"Keyword not allowed in a read: {m.group(1).upper()}"
    if re.search(r"\bFOR\s+UPDATE\b", s, re.I):
        return "FOR UPDATE is not allowed"
    return None


def bind_names(sql: str) -> List[str]:
    seen: List[str] = []
    for b in _BIND_RE.findall(strip_literals(sql)):
        if b.lower() not in seen:
            seen.append(b.lower())
    return seen


def pick_binds(sql: str, values: Dict[str, Any]) -> Tuple[Dict[str, Any], List[str]]:
    """Exactly the binds the SQL uses -> (binds, missing names)."""
    low = {k.lower(): v for k, v in (values or {}).items()}
    out, missing = {}, []
    for b in bind_names(sql):
        if b in low:
            out[b] = low[b]
        else:
            missing.append(b)
    return out, missing


def norm_value(v: Any) -> Any:
    if v is None:
        return None
    if isinstance(v, _dt.datetime):
        return v.isoformat(sep=" ", timespec="seconds")
    if isinstance(v, _dt.date):
        return v.isoformat()
    if isinstance(v, decimal.Decimal):
        return int(v) if v == v.to_integral_value() and abs(v) < 2 ** 53 else float(v)
    if hasattr(v, "read"):
        return v.read()
    return v


# ============================================================================
# Oracle
# ============================================================================

_LOST = ("DPY-4011", "DPY-1001", "DPY-4005", "DPI-1080", "DPI-1010", "ORA-03113", "ORA-03114", "ORA-03135",
         "ORA-02396", "ORA-00028", "ORA-01012", "ORA-12537", "ORA-12547")

_odb_lock = threading.Lock()
_odb_ready = False


def _oracledb():
    global _odb_ready
    import oracledb
    with _odb_lock:
        if not _odb_ready:
            oracledb.defaults.fetch_lobs = False          # CLOBs as str
            lib = _env("ORACLE_CLIENT_LIB_DIR")
            if lib:
                try:
                    oracledb.init_oracle_client(lib_dir=lib)
                except Exception as e:  # noqa: BLE001
                    logger.warning("oracledb thick mode not enabled: %s", e)
            _odb_ready = True
    return oracledb


def _dsn() -> str:
    if _env("ORACLE_DSN"):
        return _env("ORACLE_DSN")
    sid, svc = _env("ORACLE_SID"), _env("ORACLE_SERVICE_NAME")
    target = f"(SERVICE_NAME={svc})" if svc else f"(SID={sid})"
    t = _env("ORACLE_CONNECT_TIMEOUT_S", "20")
    return (f"(DESCRIPTION=(CONNECT_TIMEOUT={t})(TRANSPORT_CONNECT_TIMEOUT={t})(EXPIRE_TIME=1)"
            f"(ADDRESS=(PROTOCOL=TCP)(HOST={_env('ORACLE_HOST')})(PORT={_env('ORACLE_PORT', '1521')}))"
            f"(CONNECT_DATA={target}))")


LOGINS = {
    "ro": ("ORACLE_RO_USERNAME", "ORACLE_RO_PASSWORD", "GLAUDIT_RO"),
    "writer": ("ORACLE_WRITER_USERNAME", "ORACLE_WRITER_PASSWORD", "GLAUDIT_WRITER"),
}


def oracle_configured(role: str = "ro") -> bool:
    u, p, _ = LOGINS[role]
    return bool((_env(p) or _env("ORACLE_PASSWORD")) and
                (_env("ORACLE_DSN") or (_env("ORACLE_HOST") and (_env("ORACLE_SID") or _env("ORACLE_SERVICE_NAME")))))


class OraclePool:
    def __init__(self, role: str, max_size: int):
        self.role = role
        self.max_size = max_size
        self._pool = None
        self._lock = threading.Lock()

    def _init(self):
        if self._pool is not None:
            return
        with self._lock:
            if self._pool is not None:
                return
            odb = _oracledb()
            u, p, default_user = LOGINS[self.role]
            if _env(p):
                user, pw = _env(u) or default_user, _env(p)
            else:                                   # no own login set: shared ORACLE_USERNAME (e.g. apps)
                user, pw = _env("ORACLE_USERNAME"), _env("ORACLE_PASSWORD")
            kw = dict(user=user, password=pw, dsn=_dsn(), min=1, max=self.max_size, increment=1)
            try:
                self._pool = odb.create_pool(**kw, getmode=odb.POOL_GETMODE_TIMEDWAIT, wait_timeout=120000,
                                             ping_interval=10)
            except TypeError:
                self._pool = odb.create_pool(**kw)
            logger.info("Oracle pool %s ready (%s, max %s)", self.role, user, self.max_size)

    @contextmanager
    def conn(self, timeout_sec: Optional[float] = None):
        self._init()
        try:
            c = self._pool.acquire()
        except Exception as e:  # noqa: BLE001
            raise DBError(f"No Oracle connection ({self.role}): {e}") from e
        lost = False
        try:
            c.call_timeout = int((timeout_sec or 120) * 1000)
            schema = (_env("ORACLE_CURRENT_SCHEMA") or _env("ORACLE_RO_CURRENT_SCHEMA") or "APPS").upper()
            if schema and re.fullmatch(r"[A-Z][A-Z0-9_$#]{0,127}", schema):
                c.current_schema = schema          # unqualified EBS and RAC_GL_AUDIT_* names resolve
            yield c
        except Exception as e:  # noqa: BLE001
            lost = any(code in str(e) for code in _LOST)
            raise
        finally:
            try:
                if lost:
                    self._pool.drop(c)
                else:
                    self._pool.release(c)
            except Exception:  # noqa: BLE001
                pass

    def read(self, sql: str, binds: Dict[str, Any], max_rows: int, timeout_sec: Optional[float]):
        for attempt in range(2):
            try:
                with self.conn(timeout_sec) as c:
                    cur = c.cursor()
                    cur.arraysize = 1000
                    cur.prefetchrows = 1000
                    cur.execute(sql, binds)
                    cols = [d[0].lower() for d in cur.description]
                    rows = cur.fetchmany(max_rows + 1)
                    more = len(rows) > max_rows
                    return [{k: norm_value(v) for k, v in zip(cols, r)} for r in rows[:max_rows]], more
            except Exception as e:  # noqa: BLE001
                if attempt == 0 and any(code in str(e) for code in _LOST):
                    time.sleep(1)
                    continue
                raise


_pools: Dict[str, OraclePool] = {}
_pools_lock = threading.Lock()


def oracle_pool(role: str) -> OraclePool:
    with _pools_lock:
        if role not in _pools:
            _pools[role] = OraclePool(role, settings.RO_POOL_MAX if role == "ro" else settings.WRITER_POOL_MAX)
        return _pools[role]


# ============================================================================
# SQLite (demo)
# ============================================================================

JULIAN_EPOCH = 2440587.5          # 1970-01-01 00:00 UTC


def to_julian(v: Any) -> Any:
    if isinstance(v, _dt.datetime):
        return JULIAN_EPOCH + v.replace(tzinfo=_dt.timezone.utc).timestamp() / 86400.0
    if isinstance(v, _dt.date):
        return to_julian(_dt.datetime(v.year, v.month, v.day))
    if isinstance(v, decimal.Decimal):
        return float(v)
    return v


def from_julian(x: float) -> str:
    d = _dt.datetime(1970, 1, 1) + _dt.timedelta(days=x - JULIAN_EPOCH)
    d = d.replace(microsecond=0)
    return d.date().isoformat() if d.time() == _dt.time(0) else d.isoformat(sep=" ")


_DATE_COL = re.compile(r"(date|_at$|first_used|last_used|_start$|_end$)", re.I)


def demo_paths() -> Tuple[str, str]:
    return str(settings.DATA_DIR / "demo_ebs.sqlite"), str(settings.DATA_DIR / "demo_audit.sqlite")


class SQLiteBackend:
    """Per-thread connections. ro: EBS file + audit file attached, query_only. writer: the audit file."""

    def __init__(self):
        self._local = threading.local()
        self.write_lock = threading.RLock()

    def _conn(self, role: str) -> sqlite3.Connection:
        c = getattr(self._local, role, None)
        if c is None:
            ebs, audit = demo_paths()
            if role == "ro":
                c = sqlite3.connect(ebs, timeout=30, check_same_thread=False)
                c.execute(f"ATTACH DATABASE '{audit}' AS audit")
                c.execute("PRAGMA query_only=ON")
            else:
                c = sqlite3.connect(audit, timeout=30, check_same_thread=False, isolation_level=None)
            c.execute("PRAGMA busy_timeout=30000")
            setattr(self._local, role, c)
        return c

    def read(self, sql: str, binds: Dict[str, Any], max_rows: int, timeout_sec: Optional[float]):
        c = self._conn("ro")
        deadline = time.time() + (timeout_sec or 120)
        c.set_progress_handler(lambda: 1 if time.time() > deadline else 0, 20000)
        try:
            cur = c.execute(sql, {k: to_julian(v) for k, v in binds.items()})
            cols = [d[0].lower() for d in cur.description]
            rows = cur.fetchmany(max_rows + 1)
        except sqlite3.OperationalError as e:
            if "interrupted" in str(e):
                raise DBError(f"Query time limit reached ({timeout_sec}s)") from e
            raise
        finally:
            c.set_progress_handler(None, 0)
        more = len(rows) > max_rows
        out = []
        for r in rows[:max_rows]:
            d = {}
            for k, v in zip(cols, r):
                if isinstance(v, float) and 2400000 < v < 2500000 and _DATE_COL.search(k):
                    v = from_julian(v)
                d[k] = v
            out.append(d)
        return out, more

    def writer_conn(self) -> sqlite3.Connection:
        return self._conn("writer")


_sqlite: Optional[SQLiteBackend] = None
_sqlite_lock = threading.Lock()


def sqlite_backend() -> SQLiteBackend:
    global _sqlite
    with _sqlite_lock:
        if _sqlite is None:
            from gl_check_runner_agent.tools import demo_setup
            demo_setup.ensure_demo()
            _sqlite = SQLiteBackend()
        return _sqlite


_translated: Dict[str, str] = {}
_tr_lock = threading.Lock()


def to_sqlite(sql: str) -> str:
    with _tr_lock:
        hit = _translated.get(sql)
    if hit:
        return hit
    import sqlglot
    s = re.sub(r"\bSYSDATE\b", "JULIANDAY('now')", sql, flags=re.I)
    s = re.sub(r"\bAPPS\.", "", s, flags=re.I)
    if settings.AUDIT_SCHEMA:
        s = re.sub(rf"\b{re.escape(settings.AUDIT_SCHEMA)}\.", "", s, flags=re.I)
    out = sqlglot.transpile(s, read="oracle", write="sqlite")[0]
    with _tr_lock:
        _translated[sql] = out
    return out


def backend() -> str:
    return "sqlite" if settings.DEMO_MODE else "oracle"


# ============================================================================
# Public: the GLAUDIT_RO read
# ============================================================================

def ro_read(sql: str, values: Optional[Dict[str, Any]] = None, max_rows: int = 10000,
            timeout_sec: Optional[float] = None) -> Tuple[List[Dict[str, Any]], bool]:
    """One read-only statement as GLAUDIT_RO -> (rows with lower-case keys, more_rows_than_max)."""
    problem = read_only_problem(sql)
    if problem:
        raise DBError(problem)
    binds, missing = pick_binds(sql, values or {})
    if missing:
        raise DBError("No value for bind variable(s): " + ", ".join(":" + m for m in missing))
    sql = sql.strip().rstrip(";")
    if settings.SQL_DEBUG_MODE:
        logger.info("RO %s\n%s", binds, sql)
    try:
        if backend() == "sqlite":
            return sqlite_backend().read(to_sqlite(sql), binds, max_rows, timeout_sec)
        return oracle_pool("ro").read(sql, binds, max_rows, timeout_sec)
    except DBError:
        raise
    except Exception as e:  # noqa: BLE001
        raise DBError(str(e).splitlines()[0][:1500] if str(e) else repr(e)) from e


def ro_rows(sql: str, values: Optional[Dict[str, Any]] = None, max_rows: int = 100000,
            timeout_sec: Optional[float] = None) -> List[Dict[str, Any]]:
    return ro_read(sql, values, max_rows, timeout_sec)[0]


def T(name: str) -> str:
    """A RAC_GL_AUDIT_* table or sequence name: unqualified unless AUDIT_SCHEMA is set (never in the demo)."""
    if settings.AUDIT_SCHEMA and backend() == "oracle":
        return f"{settings.AUDIT_SCHEMA}.{name}"
    return name


def health() -> Dict[str, Any]:
    out: Dict[str, Any] = {"backend": backend()}
    try:
        if backend() == "sqlite":
            out["ledgers"] = ro_rows("SELECT COUNT(*) AS n FROM gl_ledgers")[0]["n"]
        else:
            out.update(ro_rows("SELECT SYS_CONTEXT('USERENV','DB_NAME') AS db_name, "
                               "SYS_CONTEXT('USERENV','SESSION_USER') AS session_user FROM dual")[0])
        out["ok"] = True
    except Exception as e:  # noqa: BLE001
        out.update(ok=False, error=str(e)[:400])
    return out
