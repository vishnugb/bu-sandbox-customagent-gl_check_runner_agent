"""What starts a run: the GL Audit assistant (level 1), the scheduler or the Run now button."""

from typing import List, Literal, Optional

from pydantic import BaseModel, Field, field_validator


class RunRequest(BaseModel):
    ledger_id: int = Field(..., description="GL_LEDGERS.LEDGER_ID")
    period_name: str = Field(..., description="GL period, e.g. OCT-26")
    trigger_type: Literal["SCHEDULE", "EVENT", "RUN_NOW", "ASSISTANT"] = "RUN_NOW"
    started_by: str = Field("SYSADMIN", description="User or scheduler")
    check_codes: Optional[List[str]] = Field(None, description="Optional subset of ACTIVE check codes")

    @field_validator("period_name")
    @classmethod
    def _upper(cls, v: str) -> str:
        return v.strip().upper()

    @field_validator("check_codes")
    @classmethod
    def _codes(cls, v):
        if not v:
            return None
        return [c.strip().upper() for c in v if c and c.strip()]
