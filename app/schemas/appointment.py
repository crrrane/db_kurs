from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class AppointmentCreate(BaseModel):
    """Входная схема для создания записи на приём."""
    patient_id: int = Field(..., gt=0)
    doctor_id: int = Field(..., gt=0)
    starts_at: datetime


class AppointmentOut(BaseModel):
    """Выходная схема: что API вернёт после успешной записи."""
    model_config = ConfigDict(from_attributes=True)

    appointment_id: int
    patient_id: int
    doctor_id: int
    starts_at: datetime
    booked_at: datetime
    status: str
