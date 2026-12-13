from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Integer, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.models.patient import Base


class Visit(Base):
    __tablename__ = "visits"

    visit_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    appointment_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("appointments.appointment_id"), unique=True
    )
    visited_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default="clock_timestamp()"
    )
    complaints: Mapped[str] = mapped_column(Text)
    conclusion: Mapped[str] = mapped_column(Text)
