from datetime import datetime

from fastapi import APIRouter, Depends, Query
from sqlalchemy import and_, exists, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.models.appointment import Appointment
from app.models.doctor import Doctor
from app.models.slot import Slot, Specialty
from app.schemas.slot import SlotOut

router = APIRouter(prefix="/slots", tags=["slots"])


def _free_condition():
    """Условие "слот свободен": нет активной записи на этот слот."""
    return ~exists().where(
        and_(
            Appointment.doctor_id == Slot.doctor_id,
            Appointment.starts_at == Slot.starts_at,
            Appointment.status != "отменён",
        )
    )


@router.get("", response_model=list[SlotOut])
def list_slots(
    db: Session = Depends(get_db),
    limit: int = Query(20, ge=1, le=100),
    offset: int = Query(0, ge=0),
    doctor_id: int | None = Query(None, description="Фильтр по врачу"),
    specialty_id: int | None = Query(None, description="Фильтр по специальности"),
    date_from: datetime | None = Query(None, description="Начало диапазона (UTC)"),
    date_to: datetime | None = Query(None, description="Конец диапазона (UTC)"),
    only_free: bool = Query(False, description="Только свободные слоты"),
):
    stmt = (
        select(
            Slot.doctor_id,
            Slot.starts_at,
            Slot.room,
            Slot.specialty_id,
            Specialty.name.label("specialty_name"),
            Doctor.full_name.label("doctor_name"),
            _free_condition().label("is_free"),
        )
        .join(Doctor, Doctor.doctor_id == Slot.doctor_id)
        .join(Specialty, Specialty.specialty_id == Slot.specialty_id)
    )

    if doctor_id is not None:
        stmt = stmt.where(Slot.doctor_id == doctor_id)
    if specialty_id is not None:
        stmt = stmt.where(Slot.specialty_id == specialty_id)
    if date_from is not None:
        stmt = stmt.where(Slot.starts_at >= date_from)
    if date_to is not None:
        stmt = stmt.where(Slot.starts_at <= date_to)

    if only_free:
        stmt = stmt.where(_free_condition())

    stmt = stmt.order_by(Slot.starts_at, Slot.doctor_id).limit(limit).offset(offset)

    rows = db.execute(stmt).all()
    return [SlotOut(**row._mapping) for row in rows]
