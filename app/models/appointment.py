from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.models.patient import Base


class Appointment(Base):
    __tablename__ = "appointments"

    appointment_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    patient_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("patients.patient_id")
    )
    doctor_id: Mapped[int] = mapped_column(Integer, ForeignKey("doctors.doctor_id"))
    starts_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    booked_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default="clock_timestamp()"
    )
    status: Mapped[str] = mapped_column(
        String(15), server_default="'записан'"
    )
