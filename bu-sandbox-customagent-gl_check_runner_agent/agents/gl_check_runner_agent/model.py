"""
The Investigator's model (the only AI step of the Check Runner).

LLM_PROVIDER = azure | openai | oci | none
  azure  : Azure OpenAI (AZURE_OPENAI_*), sample deployment gpt-4o (RAC_GL_AUDIT_PARAMETERS.AI_MODEL)
  openai : OpenAI API (OPENAI_API_KEY, OPENAI_MODEL)
  oci    : OCI Generative AI (OCI_*), same connection as the Check Builder agent
  none   : no AI. A rules investigator explains each exception from its signals; its answer goes
           through the same claims check (useful for tests and the demo).

Structured output: the answer is requested against a JSON schema (schemas/investigation.py), so it
never needs re-parsing or a second call. AI_STRUCTURED_OUTPUT = json_schema | json_object
(older Azure API versions only accept json_object; the schema is then put in the prompt).
Temperature and time limit come from RAC_GL_AUDIT_PARAMETERS (AI_TEMPERATURE, AI_TIMEOUT_SECONDS).
"""

from __future__ import annotations

import json
import random
import logging
import os
import re
import threading
import time
import uuid
from typing import Any, Dict, Optional, Tuple

import gl_check_runner_agent as settings  # noqa: F401  (loads .env)

logger = logging.getLogger(__name__)


def _env(name: str, default: str = "") -> str:
    return os.getenv(name, default).strip().strip("'\"")


def _azure_ready() -> bool:
    return all(_env(k) for k in ("AZURE_OPENAI_ENDPOINT", "AZURE_OPENAI_API_KEY", "AZURE_OPENAI_API_VERSION",
                                 "AZURE_OPENAI_DEPLOYMENT"))


def _openai_ready() -> bool:
    return bool(_env("OPENAI_API_KEY"))


def _oci_ready() -> bool:
    return all(_env(k) for k in ("OCI_USER_ID", "OCI_TENANCY_ID", "OCI_FINGERPRINT", "OCI_KEY_FILE_PATH",
                                 "OCI_COMPARTMENT_ID", "OCI_REGION", "OCI_GENAI_MODEL_ID"))


def llm_provider() -> str:
    p = _env("LLM_PROVIDER").lower()
    if p in ("azure", "openai", "oci", "none"):
        return p
    if _azure_ready():
        return "azure"
    if _openai_ready():
        return "openai"
    if _oci_ready():
        return "oci"
    return "none"


def llm_configured() -> bool:
    p = llm_provider()
    return (p == "azure" and _azure_ready()) or (p == "openai" and _openai_ready()) or (p == "oci" and _oci_ready())


def model_name() -> str:
    p = llm_provider()
    if p == "azure":
        return _env("AZURE_OPENAI_DEPLOYMENT", "gpt-4o")
    if p == "openai":
        return _env("OPENAI_MODEL", "gpt-4o")
    if p == "oci":
        return _env("OCI_GENAI_MODEL_ID")
    return "rules-investigator"


# ---------------------------------------------------------------------------
# OCI Generative AI adapter
# ---------------------------------------------------------------------------

class _Reply:
    def __init__(self, content: str, usage: Optional[Dict[str, int]] = None):
        self.content = content
        self.usage_metadata = usage or {}


class OCIChatLLM:
    def __init__(self, temperature: float, timeout: float):
        import oci
        from oci.generative_ai_inference import GenerativeAiInferenceClient
        self._m = oci.generative_ai_inference.models
        config = {"user": _env("OCI_USER_ID"), "tenancy": _env("OCI_TENANCY_ID"), "fingerprint": _env("OCI_FINGERPRINT"),
                  "key_file": os.path.expanduser(_env("OCI_KEY_FILE_PATH")), "region": _env("OCI_REGION")}
        oci.config.validate_config(config)
        endpoint = _env("OCI_GENAI_ENDPOINT").split("/20231130")[0] or \
            f"https://inference.generativeai.{config['region']}.oci.oraclecloud.com"
        self._client = GenerativeAiInferenceClient(config, service_endpoint=endpoint, timeout=(10, timeout))
        self._model, self._compartment = _env("OCI_GENAI_MODEL_ID"), _env("OCI_COMPARTMENT_ID")
        self._temperature = temperature
        self._max_tokens = int(_env("OCI_GENAI_MAX_TOKENS", "4000") or 4000)
        self._effort = _env("AI_REASONING_EFFORT").upper()

    def invoke(self, messages, config=None, max_tokens: Optional[int] = None) -> _Reply:
        m = self._m
        out = []
        for role, text in messages:
            content = [m.TextContent(text=str(text))]
            out.append(m.SystemMessage(content=content) if role == "system" else
                       m.AssistantMessage(content=content) if role in ("ai", "assistant") else
                       m.UserMessage(content=content))
        kw = dict(api_format=m.BaseChatRequest.API_FORMAT_GENERIC, messages=out,
                  max_tokens=max_tokens or self._max_tokens, temperature=self._temperature)
        if (self._effort in ("LOW", "MEDIUM", "HIGH") and "non-reasoning" not in self._model.lower()
                and "reasoning_effort" in m.GenericChatRequest().swagger_types):   # non-reasoning models reject it
            kw["reasoning_effort"] = self._effort
        req = m.GenericChatRequest(**kw)
        resp = self._client.chat(m.ChatDetails(serving_mode=m.OnDemandServingMode(model_id=self._model),
                                               chat_request=req, compartment_id=self._compartment))
        chat = resp.data.chat_response
        text = "".join(getattr(c, "text", "") or "" for c in (chat.choices[0].message.content or []))
        u = getattr(chat, "usage", None)
        return _Reply(text, {"input_tokens": int(getattr(u, "prompt_tokens", 0) or 0),
                             "output_tokens": int(getattr(u, "completion_tokens", 0) or 0)} if u else {})


_cache: Dict[Tuple, Any] = {}
_lock = threading.Lock()


def _structured_mode() -> str:
    v = _env("AI_STRUCTURED_OUTPUT").lower()
    if v in ("json_schema", "json_object"):
        return v
    return "json_schema" if llm_provider() == "openai" else "json_object"


def _get(temperature: float, timeout: float, schema: Optional[Dict[str, Any]]):
    provider = llm_provider()
    mode = _structured_mode()
    key = (provider, temperature, timeout, mode if schema else None)
    with _lock:
        if key in _cache:
            return _cache[key]
        if provider == "oci":
            llm = OCIChatLLM(temperature, timeout)
        elif provider in ("azure", "openai"):
            fmt = None
            if schema is not None:
                fmt = ({"type": "json_schema", "json_schema": {"name": "investigation", "schema": schema, "strict": False}}
                       if mode == "json_schema" else {"type": "json_object"})
            extra = {"model_kwargs": {"response_format": fmt}} if fmt else {}
            if provider == "azure":
                from langchain_openai import AzureChatOpenAI
                llm = AzureChatOpenAI(azure_endpoint=_env("AZURE_OPENAI_ENDPOINT"), api_key=_env("AZURE_OPENAI_API_KEY"),
                                      api_version=_env("AZURE_OPENAI_API_VERSION"),
                                      azure_deployment=_env("AZURE_OPENAI_DEPLOYMENT"), temperature=temperature,
                                      timeout=timeout, max_retries=2, **extra)
            else:
                from langchain_openai import ChatOpenAI
                llm = ChatOpenAI(model=_env("OPENAI_MODEL", "gpt-4o"), api_key=_env("OPENAI_API_KEY"),
                                 temperature=temperature, timeout=timeout, max_retries=2, **extra)
        else:
            raise RuntimeError("No LLM configured (LLM_PROVIDER=none)")
        _cache[key] = llm
        return llm


def _transient(e: Exception) -> bool:
    """Worth another try: rate limit (429), server busy (5xx), timeouts and dropped connections."""
    status = getattr(e, "status", None) or getattr(e, "status_code", None)
    if status in (429, 500, 502, 503, 504):
        return True
    m = f"{type(e).__name__} {e}".lower()
    return any(k in m for k in ("timed out", "timeout", "too many requests", "toomanyrequests", "throttl",
                                "temporarily", "connection aborted", "connection reset", "remotedisconnected"))


def _extract_json(text: str) -> Dict[str, Any]:
    t = (text or "").strip()
    if "```" in t:
        for part in t.split("```")[1::2]:
            part = part.strip()
            part = part[4:].strip() if part.lower().startswith("json") else part
            if part.startswith("{") or part.startswith("["):
                t = part
                break
    try:
        return json.loads(t)
    except ValueError:
        if t.lstrip().startswith("["):                   # a list of answers (batch reply)
            m = re.search(r"\[.*\]", t, flags=re.S)
            if m:
                return json.loads(m.group(0))
        m = re.search(r"\{.*\}", t, flags=re.S)
        if m:
            return json.loads(m.group(0))
        raise ValueError(f"AI did not return JSON: {t[:300]}")


def max_tokens_per_answer() -> int:
    return int(_env("OCI_GENAI_MAX_TOKENS", "1500") or 1500)


def chat_structured(system: str, user: str, schema: Dict[str, Any], temperature: float = 0.1,
                    timeout: float = 90, trace_id: Optional[str] = None,
                    max_tokens: Optional[int] = None) -> Tuple[Dict[str, Any], Dict[str, int]]:
    """One structured answer -> (dict, {"tokens_in","tokens_out"})."""
    llm = _get(temperature, timeout, schema)
    if _structured_mode() == "json_object" or llm_provider() == "oci":
        system = system + "\n\nReturn ONLY one JSON object that follows this JSON schema:\n" + json.dumps(schema)
    msgs = [("system", system), ("human", user)]
    cfg = None
    if trace_id and llm_provider() in ("azure", "openai"):
        try:
            cfg = {"run_id": uuid.UUID(trace_id), "run_name": "check_runner.investigate",
                   "tags": ["gl_audit", "check_runner"]}
        except ValueError:
            cfg = None
    retries = 0
    for attempt in range(3):                       # busy / timeout -> wait and try again (2 retries)
        try:
            kw = {"max_tokens": max_tokens} if max_tokens else {}
            reply = llm.invoke(msgs, config=cfg, **kw) if cfg else llm.invoke(msgs, **kw)
            break
        except Exception as e:  # noqa: BLE001
            if attempt == 2 or not _transient(e):
                raise
            retries += 1
            time.sleep(2 * (attempt + 1) + random.random())
    um = getattr(reply, "usage_metadata", None) or {}
    usage = {"tokens_in": int(um.get("input_tokens", 0) or 0), "tokens_out": int(um.get("output_tokens", 0) or 0),
             "retries": retries}
    return _extract_json(str(reply.content)), usage


def test_llm() -> Dict[str, Any]:
    provider = llm_provider()
    if not llm_configured():
        return {"ok": provider == "none", "provider": provider, "model": model_name(),
                "note": "LLM_PROVIDER=none: the rules investigator explains exceptions"}
    t0 = time.time()
    try:
        out, _ = chat_structured("You answer in JSON.", 'Return {"reply": "pong"}',
                                 {"type": "object", "properties": {"reply": {"type": "string"}}}, 0, 30)
        return {"ok": True, "provider": provider, "model": model_name(), "reply": out.get("reply"),
                "elapsed": f"{time.time() - t0:.2f}s"}
    except Exception as e:  # noqa: BLE001
        return {"ok": False, "provider": provider, "model": model_name(), "error": str(e)[:400]}
