"""
GLAUDIT_WRITER — the only code path that writes (RAC_GL_AUDIT_* run tables, no schema prefix). Plain Python nodes call it; the AI never does.

Performance rules from the design:
  * bulk: cursor.executemany per table, one commit per batch (a check, or an exception package)
  * sequence values in one call: SELECT <seq>.NEXTVAL FROM dual CONNECT BY LEVEL <= :n
  * CLOB sizes declared with cursor.setinputsizes (ROW_JSON, ROWS_JSON, CLAIMS_JSON ...)
  * the audit log is buffered in memory and written with the batch it belongs to
"""

from __future__ import annotations

import datetime as _dt
import decimal
import json
import logging
import threading
from typing import Any, Dict, Iterable, List, Optional, Sequence, Tuple

import gl_check_runner_agent as settings
from gl_check_runner_agent.tools import db

logger = logging.getLogger(__name__)

# table -> (id column, sequence, columns in insert order, CLOB columns)
TABLES: Dict[str, Tuple[Optional[str], Optional[str], List[str], List[str]]] = {
    "RAC_GL_AUDIT_RUNS": ("RUN_ID", "RAC_GL_AUDIT_RUNS_S",
                          ["RUN_ID", "LEDGER_ID", "PERIOD_NAME", "TRIGGER_TYPE", "STARTED_BY", "STARTED_AT",
                           "ENDED_AT", "STATUS", "CHECKS_RUN", "EXCEPTIONS_FOUND", "CONFIG_SNAPSHOT_JSON",
                           "ERROR_TEXT"], ["CONFIG_SNAPSHOT_JSON"]),
    "RAC_GL_AUDIT_EXCEPTIONS": ("EXCEPTION_ID", "RAC_GL_AUDIT_EXCEPTIONS_S",
                                ["EXCEPTION_ID", "RUN_ID", "CHECK_CODE", "TYPE_CODE", "VARIANT_KEY", "REVISION_NO",
                                 "SHAPE_CODE", "LEDGER_ID", "PERIOD_NAME", "EXCEPTION_KEY", "COMPANY", "ACCOUNT",
                                 "CCID", "JE_HEADER_ID", "JE_LINE_NUM", "GROUP_VALUE", "ITEM_ID", "ITEM_REF",
                                 "AMOUNT", "ROW_JSON", "RUN_STATE", "FIRST_SEEN_RUN_ID", "STATUS"], ["ROW_JSON"]),
    "RAC_GL_AUDIT_EVIDENCE": ("EVIDENCE_ID", "RAC_GL_AUDIT_EVIDENCE_S",
                              ["EVIDENCE_ID", "EXCEPTION_ID", "EVIDENCE_CODE", "VARIANT_KEY", "ORIGIN", "REASON",
                               "QUERY_TEXT", "ROW_COUNT", "TRUNCATED_FLAG", "ROWS_JSON", "SUMMARY_JSON"],
                              ["QUERY_TEXT", "ROWS_JSON", "SUMMARY_JSON"]),
    "RAC_GL_AUDIT_SIGNAL_RESULTS": ("RESULT_ID", "RAC_GL_AUDIT_SIGNAL_RESULTS_S",
                                    ["RESULT_ID", "EXCEPTION_ID", "SIGNAL_CODE", "RESULT_VALUE", "RESULT_AMOUNT",
                                     "REF_TEXT", "DETAIL_JSON"], ["DETAIL_JSON"]),
    "RAC_GL_AUDIT_AI_ANSWERS": ("ANSWER_ID", "RAC_GL_AUDIT_AI_ANSWERS_S",
                                ["ANSWER_ID", "EXCEPTION_ID", "RUN_ID", "ATTEMPT_NO", "MODEL", "PROMPT_VERSION",
                                 "CAUSES_JSON", "FIXES_JSON", "EXPLANATION", "CLAIMS_JSON", "CLAIMS_PASSED",
                                 "CLAIMS_FAILED_JSON", "NEEDS_INVESTIGATION", "TRACE_ID", "TOKENS_IN", "TOKENS_OUT"],
                                ["CAUSES_JSON", "FIXES_JSON", "EXPLANATION", "CLAIMS_JSON", "CLAIMS_FAILED_JSON"]),
    "RAC_GL_AUDIT_AUDIT_LOG": ("LOG_ID", "RAC_GL_AUDIT_AUDIT_LOG_S",
                               ["LOG_ID", "EVENT_TIME", "USER_NAME", "AGENT", "ACTION", "OBJECT_TYPE", "OBJECT_KEY",
                                "QUERY_TEXT", "ROW_COUNT", "DETAIL_JSON"], ["QUERY_TEXT", "DETAIL_JSON"]),
}

# Column sizes in the DDL (VARCHAR2) — values are cut to fit so one long text never fails a batch
_MAXLEN = {"ERROR_TEXT": 4000, "EXCEPTION_KEY": 400, "GROUP_VALUE": 200, "ITEM_REF": 200, "COMPANY": 30,
           "ACCOUNT": 30, "REASON": 1000, "RESULT_VALUE": 100, "REF_TEXT": 400, "TRACE_ID": 200, "MODEL": 60,
           "OBJECT_KEY": 200, "USER_NAME": 100, "STARTED_BY": 100, "ACTION": 60, "OBJECT_TYPE": 60}


def jdump(obj: Any) -> Optional[str]:
    if obj is None:
        return None
    if isinstance(obj, str):
        return obj
    return json.dumps(obj, default=str, separators=(",", ":"))


def now() -> _dt.datetime:
    return _dt.datetime.now().replace(microsecond=0)


def _clean(col: str, v: Any) -> Any:
    if isinstance(v, decimal.Decimal):
        v = float(v)
    if isinstance(v, str) and col in _MAXLEN and len(v) > _MAXLEN[col]:
        v = v[: _MAXLEN[col] - 1] + "…"
    return v


def audit_row(action: str, object_type: str = "", object_key: Any = "", query_text: Optional[str] = None,
              row_count: Optional[int] = None, detail: Any = None, user: Optional[str] = None) -> Dict[str, Any]:
    return {"EVENT_TIME": now(), "USER_NAME": user, "AGENT": settings.AGENT_LABEL, "ACTION": action,
            "OBJECT_TYPE": object_type or None, "OBJECT_KEY": str(object_key) if object_key not in (None, "") else None,
            "QUERY_TEXT": query_text, "ROW_COUNT": row_count, "DETAIL_JSON": jdump(detail)}


# ============================================================================
# Backends
# ============================================================================

class _OracleTx:
    def __init__(self, conn):
        self.c = conn
        self.odb = db._oracledb()

    def ids(self, seq: str, n: int) -> List[int]:
        if n <= 0:
            return []
        cur = self.c.cursor()
        cur.arraysize = max(100, n)
        cur.execute(f"SELECT {db.T(seq)}.NEXTVAL FROM dual CONNECT BY LEVEL <= :n", n=n)
        return [int(r[0]) for r in cur.fetchall()]

    def many(self, table: str, cols: List[str], rows: List[Dict[str, Any]], clobs: Sequence[str]):
        if not rows:
            return
        cur = self.c.cursor()
        sizes = {}
        for k in cols:
            if k in clobs:
                sizes[k] = self.odb.DB_TYPE_CLOB
                continue
            first = next((r[k] for r in rows if r.get(k) is not None), None)
            if isinstance(first, (_dt.datetime, _dt.date)):
                sizes[k] = self.odb.DB_TYPE_DATE
            elif isinstance(first, (int, float)) and not isinstance(first, bool):
                sizes[k] = self.odb.DB_TYPE_NUMBER
            else:
                sizes[k] = max(1, max(len(str(r.get(k) or "")) for r in rows))
        cur.setinputsizes(**sizes)
        sql = f"INSERT INTO {db.T(table)} ({', '.join(cols)}) VALUES ({', '.join(':' + c for c in cols)})"
        cur.executemany(sql, rows)

    def exec(self, sql: str, binds: Dict[str, Any], clobs: Sequence[str] = ()):
        cur = self.c.cursor()
        if clobs:
            cur.setinputsizes(**{k: self.odb.DB_TYPE_CLOB for k in clobs if k in binds})
        cur.execute(sql, binds)
        return cur.rowcount

    def exec_many(self, sql: str, rows: List[Dict[str, Any]]):
        if rows:
            self.c.cursor().executemany(sql, rows)

    def query(self, sql: str, binds: Dict[str, Any]) -> List[Dict[str, Any]]:
        cur = self.c.cursor()
        cur.arraysize = 1000
        cur.execute(sql, binds)
        cols = [d[0].upper() for d in cur.description]
        return [dict(zip(cols, [db.norm_value(v) for v in r])) for r in cur.fetchall()]


class _SQLiteTx:
    def __init__(self, conn):
        self.c = conn

    @staticmethod
    def _v(v):
        if isinstance(v, (_dt.datetime, _dt.date)):
            return db.norm_value(v)
        if isinstance(v, decimal.Decimal):
            return float(v)
        return v

    def ids(self, seq: str, n: int) -> List[int]:
        if n <= 0:
            return []
        t = db.T("RAC_SEQ")
        row = self.c.execute(f"SELECT LAST_VALUE FROM {t} WHERE SEQ_NAME = ?", (seq,)).fetchone()
        last = row[0] if row else 0
        if row:
            self.c.execute(f"UPDATE {t} SET LAST_VALUE = ? WHERE SEQ_NAME = ?", (last + n, seq))
        else:
            self.c.execute(f"INSERT INTO {t} (SEQ_NAME, LAST_VALUE) VALUES (?, ?)", (seq, n))
        return list(range(last + 1, last + n + 1))

    def many(self, table: str, cols: List[str], rows: List[Dict[str, Any]], clobs: Sequence[str]):
        if not rows:
            return
        sql = f"INSERT INTO {db.T(table)} ({', '.join(cols)}) VALUES ({', '.join(':' + c for c in cols)})"
        self.c.executemany(sql, [{k: self._v(r.get(k)) for k in cols} for r in rows])

    def exec(self, sql: str, binds: Dict[str, Any], clobs: Sequence[str] = ()):
        return self.c.execute(sql, {k: self._v(v) for k, v in binds.items()}).rowcount

    def exec_many(self, sql: str, rows: List[Dict[str, Any]]):
        if rows:
            self.c.executemany(sql, [{k: self._v(v) for k, v in r.items()} for r in rows])

    def query(self, sql: str, binds: Dict[str, Any]) -> List[Dict[str, Any]]:
        cur = self.c.execute(sql, {k: self._v(v) for k, v in binds.items()})
        cols = [d[0].upper() for d in cur.description]
        return [dict(zip(cols, r)) for r in cur.fetchall()]


class transaction:
    """with transaction() as tx: ... -> one commit (rollback on error)."""

    def __enter__(self):
        if db.backend() == "sqlite":
            be = db.sqlite_backend()
            be.write_lock.acquire()
            self._conn = be.writer_conn()
            self._conn.execute("BEGIN")
            self._release = be.write_lock.release
            self.tx = _SQLiteTx(self._conn)
        else:
            self._cm = db.oracle_pool("writer").conn(600)
            self._conn = self._cm.__enter__()
            self._release = None
            self.tx = _OracleTx(self._conn)
        return self.tx

    def __exit__(self, exc_type, exc, tb):
        try:
            if exc_type is None:
                self._conn.commit()
            else:
                self._conn.rollback()
        finally:
            if self._release:
                self._release()
            else:
                self._cm.__exit__(exc_type, exc, tb)
        return False


# ============================================================================
# Batches
# ============================================================================

class Batch:
    """Rows for several tables, written with executemany and ONE commit."""

    def __init__(self):
        self.rows: Dict[str, List[Dict[str, Any]]] = {}
        self.lock = threading.Lock()

    def add(self, table: str, row: Dict[str, Any]):
        with self.lock:
            self.rows.setdefault(table, []).append(row)

    def extend(self, table: str, rows: Iterable[Dict[str, Any]]):
        with self.lock:
            self.rows.setdefault(table, []).extend(rows)

    def take(self) -> "Batch":
        with self.lock:
            b = Batch()
            b.rows, self.rows = self.rows, {}
            return b

    def __len__(self):
        return sum(len(v) for v in self.rows.values())

    def write(self, tx) -> Dict[str, List[int]]:
        """Assign ids (one sequence call per table) and insert. Returns the ids given per table."""
        given: Dict[str, List[int]] = {}
        order = ["RAC_GL_AUDIT_RUNS", "RAC_GL_AUDIT_EXCEPTIONS", "RAC_GL_AUDIT_EVIDENCE",
                 "RAC_GL_AUDIT_SIGNAL_RESULTS", "RAC_GL_AUDIT_AI_ANSWERS", "RAC_GL_AUDIT_AUDIT_LOG"]
        for table in order:
            rows = self.rows.get(table) or []
            if not rows:
                continue
            idcol, seq, cols, clobs = TABLES[table]
            need = [r for r in rows if r.get(idcol) is None]
            for r, i in zip(need, tx.ids(seq, len(need))):
                r[idcol] = i
            norm = [{c: _clean(c, r.get(c)) for c in cols} for r in rows]
            tx.many(table, cols, norm, clobs)
            given[table] = [r[idcol] for r in rows]
        return given

    def flush(self) -> Dict[str, List[int]]:
        if not len(self):
            return {}
        with transaction() as tx:
            return self.write(tx)


# ============================================================================
# Single statements
# ============================================================================

def next_run_id() -> int:
    with transaction() as tx:
        return tx.ids("RAC_GL_AUDIT_RUNS_S", 1)[0]


def insert_run(row: Dict[str, Any], log: Optional[Dict[str, Any]] = None) -> int:
    b = Batch()
    b.add("RAC_GL_AUDIT_RUNS", row)
    if log:
        b.add("RAC_GL_AUDIT_AUDIT_LOG", log)
    return b.flush()["RAC_GL_AUDIT_RUNS"][0]


def update_run(run_id: int, fields: Dict[str, Any], batch: Optional[Batch] = None):
    """UPDATE RAC_GL_AUDIT_RUNS (+ optional pending batch, e.g. RUN_END) in one commit."""
    fields = {k: _clean(k, v) for k, v in fields.items()}
    sets = ", ".join(f"{k} = :{k}" for k in fields)
    clobs = [k for k in fields if k in TABLES["RAC_GL_AUDIT_RUNS"][3]]
    with transaction() as tx:
        tx.exec(f"UPDATE {db.T('RAC_GL_AUDIT_RUNS')} SET {sets} WHERE RUN_ID = :run_id",
                {**fields, "run_id": run_id}, clobs)
        if batch is not None and len(batch):
            batch.write(tx)


_COPY = {
    "RAC_GL_AUDIT_EVIDENCE": ["EVIDENCE_CODE", "VARIANT_KEY", "ORIGIN", "REASON", "QUERY_TEXT", "ROW_COUNT",
                              "TRUNCATED_FLAG", "ROWS_JSON", "SUMMARY_JSON"],
    "RAC_GL_AUDIT_SIGNAL_RESULTS": ["SIGNAL_CODE", "RESULT_VALUE", "RESULT_AMOUNT", "REF_TEXT", "DETAIL_JSON"],
    "RAC_GL_AUDIT_AI_ANSWERS": ["ATTEMPT_NO", "MODEL", "PROMPT_VERSION", "CAUSES_JSON", "FIXES_JSON", "EXPLANATION",
                                "CLAIMS_JSON", "CLAIMS_PASSED", "CLAIMS_FAILED_JSON", "NEEDS_INVESTIGATION",
                                "TRACE_ID", "TOKENS_IN", "TOKENS_OUT"],
}


def copy_children(tx, pairs: List[Tuple[int, int]], run_id: int):
    """Skip unchanged (step 5): copy the earlier evidence, signal results and AI answers to the new
    exception ids. Oracle: one INSERT ... SELECT per table (executemany over the pairs)."""
    if not pairs:
        return
    if isinstance(tx, _OracleTx):
        for table, cols in _COPY.items():
            idcol, seq, _, _ = TABLES[table]
            extra_c, extra_v = ("RUN_ID, ", ":run_id, ") if table == "RAC_GL_AUDIT_AI_ANSWERS" else ("", "")
            sql = (f"INSERT INTO {db.T(table)} ({idcol}, EXCEPTION_ID, {extra_c}{', '.join(cols)}) "
                   f"SELECT {db.T(seq)}.NEXTVAL, :new_id, {extra_v}{', '.join(cols)} FROM {db.T(table)} "
                   f"WHERE EXCEPTION_ID = :old_id")
            rows = [{"new_id": n, "old_id": o, **({"run_id": run_id} if extra_c else {})} for o, n in pairs]
            tx.exec_many(sql, rows)
        return
    for table, cols in _COPY.items():
        idcol, seq, allcols, clobs = TABLES[table]
        old_ids = [o for o, _ in pairs]
        new_of = {o: n for o, n in pairs}
        src = []
        for i in range(0, len(old_ids), 500):
            chunk = old_ids[i:i + 500]
            marks = ", ".join(f":o{j}" for j in range(len(chunk)))
            src += tx.query(f"SELECT EXCEPTION_ID, {', '.join(cols)} FROM {db.T(table)} WHERE EXCEPTION_ID IN ({marks})",
                            {f"o{j}": v for j, v in enumerate(chunk)})
        out = []
        for r in src:
            row = {c: r[c] for c in cols}
            row["EXCEPTION_ID"] = new_of[r["EXCEPTION_ID"]]
            if table == "RAC_GL_AUDIT_AI_ANSWERS":
                row["RUN_ID"] = run_id
            out.append(row)
        for r, i in zip(out, tx.ids(seq, len(out))):
            r[idcol] = i
        tx.many(table, allcols, [{c: r.get(c) for c in allcols} for r in out], clobs)
