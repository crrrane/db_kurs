from datetime import datetime

from sqlalchemy.orm import Session

from app.models.appointment import Appointment


def book_appointment(
    db: Session,
    *,
    patient_id: int,
    doctor_id: int,
    starts_at: datetime,
) -> Appointment:
    """Создаёт запись на приём.

    Вся валидация — на стороне БД (FK, UNIQUE, CHECK, триггеры).
    Если что-то нарушено — SQLAlchemy кинет IntegrityError,
    глобальный handler превратит его в HTTP 4xx.
    """
    appointment = Appointment(
        patient_id=patient_id,
        doctor_id=doctor_id,
        starts_at=starts_at,
    )
    db.add(appointment)
    db.commit()
    db.refresh(appointment)
    return appointment
