"""
Demo setup (DEMO_MODE=true): builds data/demo_audit.sqlite from the setup package scripts in sql/
(01 + 02 DDL, 04-07 seeds — the same files that run on Oracle) and data/demo_ebs.sqlite from
tools/demo_data.py. Nothing here runs against Oracle.
"""

from __future__ import annotations

import logging
import os
import re
import sqlite3
import threading
from typing import List

import gl_check_runner_agent as settings
from gl_check_runner_agent.tools import db

logger = logging.getLogger(__name__)
_lock = threading.Lock()


def split_statements(text: str) -> List[str]:
    out, buf, i, n, inq = [], [], 0, len(text), False
    while i < n:
        ch = text[i]
        if inq:
            buf.append(ch)
            if ch == "'":
                if i + 1 < n and text[i + 1] == "'":
                    buf.append("'")
                    i += 2
                    continue
                inq = False
        elif ch == "'":
            inq = True
            buf.append(ch)
        elif text.startswith("--", i):
            j = text.find("\n", i)
            i = n if j < 0 else j
            continue
        elif ch == ";":
            out.append("".join(buf).strip())
            buf = []
        else:
            buf.append(ch)
        i += 1
    if "".join(buf).strip():
        out.append("".join(buf).strip())
    return out


def _ddl_to_sqlite(stmt: str) -> str:
    m = re.search(r"CREATE TABLE\s+(?:\w+\.)?(\w+)\s*\((.*)\)\s*$", stmt, re.S | re.I)
    name, body = m.group(1), m.group(2)
    cols = []
    for line in body.splitlines():
        line = line.strip().rstrip(",")
        if not line:
            continue
        if line.upper().startswith("CONSTRAINT"):
            pk = re.search(r"PRIMARY KEY\s*\(([^)]*)\)", line, re.I)
            ck = re.search(r"\bCHECK\s*(\(.*\))\s*$", line, re.I)
            if pk:
                cols.append(f"PRIMARY KEY ({pk.group(1)})")
            elif ck:
                cols.append(f"CHECK {ck.group(1)}")
            continue
        parts = line.split(None, 2)
        col, typ, rest = parts[0], parts[1], (parts[2] if len(parts) > 2 else "")
        t = "NUMERIC" if typ.upper().startswith("NUMBER") else "TEXT"
        rest = re.sub(r"DEFAULT\s+SYSDATE", "DEFAULT CURRENT_TIMESTAMP", rest, flags=re.I)
        cols.append(f"{col} {t} {rest}".strip())
    return f"CREATE TABLE {name} (\n  " + ",\n  ".join(cols) + "\n)"


def _values(s: str):
    vals, i, n = [], 0, len(s)

    def skip():
        nonlocal i
        while i < n and s[i] in " \t\r\n":
            i += 1

    def literal():
        nonlocal i
        j, buf = i + 1, []
        while True:
            if s[j] == "'":
                if j + 1 < n and s[j + 1] == "'":
                    buf.append("'")
                    j += 2
                    continue
                break
            buf.append(s[j])
            j += 1
        i = j + 1
        return "".join(buf)

    while True:
        skip()
        if i >= n:
            break
        parts = []
        while True:
            skip()
            if s[i] == "'":
                parts.append(literal())
            elif s[i:i + 8].upper() == "TO_CLOB(":
                i += 8
                skip()
                parts.append(literal())
                skip()
                i += 1
            else:
                m = re.match(r"(SYSDATE|NULL|-?\d+(?:\.\d+)?)", s[i:], re.I)
                tok = m.group(1)
                i += len(tok)
                parts.append(None if tok.upper() == "NULL" else ("__SYSDATE__" if tok.upper() == "SYSDATE"
                                                                   else (float(tok) if "." in tok else int(tok))))
            skip()
            if s[i:i + 2] == "||":
                i += 2
                continue
            break
        v = parts[0] if len(parts) == 1 else "".join(p or "" for p in parts)
        vals.append("2026-11-24 00:00:00" if v == "__SYSDATE__" else v)
        skip()
        if i < n and s[i] == ",":
            i += 1
            continue
        break
    return vals


def build_audit(path: str):
    if os.path.exists(path):
        os.remove(path)
    con = sqlite3.connect(path)
    con.execute("PRAGMA journal_mode=WAL")
    for f in ("01_create_setup_tables.sql", "02_create_run_tables.sql"):
        for st in split_statements(open(settings.SQL_DIR / f, encoding="utf-8").read()):
            if re.search(r"CREATE TABLE", st, re.I):
                con.execute(_ddl_to_sqlite(st[st.upper().index("CREATE TABLE"):]))
    con.execute("CREATE TABLE RAC_SEQ (SEQ_NAME TEXT PRIMARY KEY, LAST_VALUE INTEGER)")
    con.execute("CREATE INDEX RAC_GLA_EXC_N1 ON RAC_GL_AUDIT_EXCEPTIONS (RUN_ID)")
    con.execute("CREATE INDEX RAC_GLA_EVD_N1 ON RAC_GL_AUDIT_EVIDENCE (EXCEPTION_ID)")
    con.execute("CREATE INDEX RAC_GLA_SRS_N1 ON RAC_GL_AUDIT_SIGNAL_RESULTS (EXCEPTION_ID)")
    con.execute("CREATE INDEX RAC_GLA_AIA_N1 ON RAC_GL_AUDIT_AI_ANSWERS (EXCEPTION_ID)")
    n = 0
    for f in ("04_seed_reference.sql", "05_seed_evidence_signals.sql", "06_seed_check_types.sql", "07_seed_checks.sql"):
        for st in split_statements(open(settings.SQL_DIR / f, encoding="utf-8").read()):
            m = re.search(r"INSERT INTO (?:\w+\.)?(\w+)\s*\(([^)]*)\)\s*VALUES\s*\((.*)\)\s*$", st, re.S)
            if not m:
                continue
            cols = [c.strip() for c in m.group(2).split(",")]
            vals = _values(m.group(3))
            con.execute(f"INSERT INTO {m.group(1)} ({', '.join(cols)}) VALUES ({', '.join('?' * len(cols))})", vals)
            n += 1
    con.commit()
    con.close()
    logger.info("demo RAC_GL_AUDIT_* tables built from %s (%d seed rows)", settings.SQL_DIR, n)


def ensure_demo(rebuild: bool = False):
    with _lock:
        ebs, audit = db.demo_paths()
        os.makedirs(os.path.dirname(ebs), exist_ok=True)
        if rebuild or not os.path.exists(audit):
            build_audit(audit)
        if rebuild or not os.path.exists(ebs):
            from gl_check_runner_agent.tools import demo_data
            demo_data.build(ebs)


def reset_demo():
    """Delete the demo files; they are rebuilt on next use (only in DEMO_MODE)."""
    for p in db.demo_paths():
        for suffix in ("", "-wal", "-shm"):
            if os.path.exists(p + suffix):
                os.remove(p + suffix)
