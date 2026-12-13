from datetime import datetime

from pydantic import BaseModel


class SlotOut(BaseModel):
    doctor_id: int
    starts_at: datetime
    room: str
    specialty_id: int
    specialty_name: str
    doctor_name: str
    is_free: bool
