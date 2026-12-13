from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class VisitCreate(BaseModel):
    appointment_id: int = Field(..., gt=0)
    complaints: str = Field(..., min_length=1)
    conclusion: str = Field(..., min_length=1)


class VisitOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    visit_id: int
    appointment_id: int
    visited_at: datetime
    complaints: str
    conclusion: str
