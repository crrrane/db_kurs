# app/models/slot.py
from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Integer, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.models.patient import Base


class Specialty(Base):
    __tablename__ = "specialties"

    specialty_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    name: Mapped[str] = mapped_column(Text)


class DoctorSpecialty(Base):
    __tablename__ = "doctor_specialties"

    doctor_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("doctors.doctor_id"), primary_key=True
    )
    specialty_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("specialties.specialty_id"), primary_key=True
    )


class Slot(Base):
    __tablename__ = "slots"

    doctor_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("doctors.doctor_id"), primary_key=True
    )
    starts_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), primary_key=True
    )
    specialty_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("specialties.specialty_id")
    )
    room: Mapped[str] = mapped_column(Text(10))