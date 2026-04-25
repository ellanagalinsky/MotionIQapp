from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class InjuryBase(BaseModel):
    body_part: str = Field(..., description="Body region key, e.g. 'lower_back', 'shoulder_left'")
    side: str = Field("center", description="left | right | both | center")
    severity: str = Field("mild", description="mild | moderate | severe")
    notes: Optional[str] = None


class InjuryCreate(InjuryBase):
    pass


class InjuryUpdate(BaseModel):
    severity: Optional[str] = None
    notes: Optional[str] = None
    is_active: Optional[bool] = None


class InjuryResponse(InjuryBase):
    id: str
    user_id: str
    is_active: bool
    date_reported: datetime

    model_config = {"from_attributes": True}
