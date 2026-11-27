"""The Investigator's structured answer (JSON schema sent to the model)."""

CLAIM = {
    "type": "object",
    "properties": {
        "kind": {"type": "string", "enum": ["AMOUNT", "FIELD", "TOTAL", "COUNT", "SIGNAL"]},
        "source": {"type": "string", "description": "E1..E13, X1..X3, S1..S34 or EXCEPTION"},
        "row": {"type": ["integer", "null"], "description": "1-based row number for AMOUNT / FIELD"},
        "column": {"type": ["string", "null"], "description": "column name, 'net' = dr - cr"},
        "value": {"type": ["number", "string"]},
        "filter": {"type": ["object", "null"], "description": "column -> value, for TOTAL / COUNT"},
        "text": {"type": "string", "description": "the statement in plain English"},
    },
    "required": ["kind", "source", "value", "text"],
}

ANSWER_SCHEMA = {
    "type": "object",
    "properties": {
        "extra_queries": {
            "type": "array", "maxItems": 3,
            "description": "Only if the evidence is not enough: read-only Oracle SELECTs on approved objects. "
                           "Leave empty when answering.",
            "items": {"type": "object", "properties": {"reason": {"type": "string"}, "sql": {"type": "string"}},
                      "required": ["reason", "sql"]},
        },
        "causes": {
            "type": "array",
            "items": {"type": "object", "properties": {
                "cause_code": {"type": "string"}, "confidence": {"type": "string", "enum": ["HIGH", "MEDIUM", "LOW"]},
                "why": {"type": "string"}}, "required": ["cause_code", "confidence", "why"]},
        },
        "fixes": {
            "type": "array",
            "items": {"type": "object", "properties": {
                "fix_code": {"type": "string"}, "why": {"type": "string"},
                "journal_hint": {"type": ["string", "null"]}}, "required": ["fix_code", "why"]},
        },
        "explanation": {"type": "string", "description": "3-6 sentences for an accountant"},
        "claims": {"type": "array", "items": CLAIM},
        "needs_investigation": {"type": "boolean"},
    },
    "required": ["causes", "fixes", "explanation", "claims", "needs_investigation"],
}
