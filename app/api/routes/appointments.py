from datetime import datetime

from fastapi import APIRouter, Depends, Query, status, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.models.appointment import Appointment
from app.schemas.appointment import AppointmentCreate, AppointmentOut
from app.services.appointment_service import book_appointment

router = APIRouter(prefix="/appointments", tags=["appointments"])

ALLOWED_ORDER = {"appointment_id", "starts_at", "booked_at", "status"}


@router.post("", response_model=AppointmentOut, status_code=status.HTTP_201_CREATED)
def create_appointment(
    payload: AppointmentCreate,
    db: Session = Depends(get_db),
):
    return book_appointment(
        db,
        patient_id=payload.patient_id,
        doctor_id=payload.doctor_id,
        starts_at=payload.starts_at,
    )


@router.get("", response_model=list[AppointmentOut])
def list_appointments(
    db: Session = Depends(get_db),
    limit: int = Query(20, ge=1, le=100),
    offset: int = Query(0, ge=0),
    order_by: str = Query("starts_at"),
    order_dir: str = Query("desc", pattern="^(asc|desc)$"),
    patient_id: int | None = Query(None, description="Фильтр по пациенту"),
    doctor_id: int | None = Query(None, description="Фильтр по врачу"),
    status_filter: str | None = Query(
        None, alias="status", description="Статус записи"
    ),
    date_from: datetime | None = Query(None, description="Начало диапазона"),
    date_to: datetime | None = Query(None, description="Конец диапазона"),
):
    if order_by not in ALLOWED_ORDER:
        order_by = "starts_at"

    stmt = select(Appointment)

    if patient_id is not None:
        stmt = stmt.where(Appointment.patient_id == patient_id)
    if doctor_id is not None:
        stmt = stmt.where(Appointment.doctor_id == doctor_id)
    if status_filter is not None:
        stmt = stmt.where(Appointment.status == status_filter)
    if date_from is not None:
        stmt = stmt.where(Appointment.starts_at >= date_from)
    if date_to is not None:
        stmt = stmt.where(Appointment.starts_at <= date_to)

    column = getattr(Appointment, order_by)
    if order_dir == "desc":
        stmt = stmt.order_by(column.desc())
    else:
        stmt = stmt.order_by(column.asc())

    stmt = stmt.limit(limit).offset(offset)
    return db.scalars(stmt).all()

@router.get("/{appointment_id}", response_model=AppointmentOut)
def get_appointment(appointment_id: int, db: Session = Depends(get_db)):
    appointment = db.get(Appointment, appointment_id)
    if appointment is None:
        raise HTTPException(
            status_code=404,
            detail=f"Запись {appointment_id} не найдена",
        )
    return appointment