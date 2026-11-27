"""Progress events per run (for the app's live view and the CLI). In memory, nothing is written."""

from __future__ import annotations

import threading
import time
from typing import Any, Callable, Dict, List

_lock = threading.Lock()
_events: Dict[int, List[Dict[str, Any]]] = {}
_listeners: List[Callable[[int, Dict[str, Any]], None]] = []
_MAX = 4000


def emit(run_id: int, node: str, message: str, **data):
    ev = {"t": round(time.time(), 3), "node": node, "message": message, **data}
    with _lock:
        lst = _events.setdefault(run_id, [])
        lst.append(ev)
        if len(lst) > _MAX:
            del lst[: len(lst) - _MAX]
        listeners = list(_listeners)
    for fn in listeners:
        try:
            fn(run_id, ev)
        except Exception:  # noqa: BLE001
            pass


def since(run_id: int, n: int) -> List[Dict[str, Any]]:
    with _lock:
        return list(_events.get(run_id, [])[n:])


def add_listener(fn: Callable[[int, Dict[str, Any]], None]):
    with _lock:
        _listeners.append(fn)


def remove_listener(fn: Callable[[int, Dict[str, Any]], None]):
    with _lock:
        if fn in _listeners:
            _listeners.remove(fn)
