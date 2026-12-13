# app/schemas/patient.py
from datetime import date

from pydantic import BaseModel, ConfigDict


class PatientOut(BaseModel):
    """Схема ответа API: что клиент получает наружу."""
    model_config = ConfigDict(from_attributes=True)

    patient_id: int
    card_number: str
    full_name: str
    birth_date: date
    phone: str