from typing import Optional

from pydantic import BaseModel, Field


class PainReportRequest(BaseModel):
    """POST /report-pain body — user taps a body region to report new pain."""
    body_part: str = Field(..., description="Body region key, e.g. 'lower_back'")
    side: str = Field("center", description="left | right | both | center")
    severity: str = Field("mild", description="mild | moderate | severe")
    notes: Optional[str] = None


class PainReportResponse(BaseModel):
    injury_id: str
    message: str
    exercises_removed: int = 0
    program_affected: bool = False
