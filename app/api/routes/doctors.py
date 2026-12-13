# app/api/routes/doctors.py
from fastapi import APIRouter, Depends, Query, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.models.doctor import Doctor
from app.schemas.doctor import DoctorOut

router = APIRouter(prefix="/doctors", tags=["doctors"])

ALLOWED_ORDER = {"doctor_id", "full_name", "email"}


@router.get("", response_model=list[DoctorOut])
def list_doctors(
    db: Session = Depends(get_db),
    limit: int = Query(20, ge=1, le=100),
    offset: int = Query(0, ge=0),
    order_by: str = Query("doctor_id"),
    search: str | None = Query(None, description="Поиск по ФИО (подстрока)"),
):
    if order_by not in ALLOWED_ORDER:
        order_by = "doctor_id"

    stmt = select(Doctor)
    if search:
        stmt = stmt.where(Doctor.full_name.ilike(f"%{search}%"))

    stmt = (
        stmt.order_by(getattr(Doctor, order_by))
        .limit(limit)
        .offset(offset)
    )
    return db.scalars(stmt).all()

@router.get("/{doctor_id}", response_model=DoctorOut)
def get_doctor(doctor_id: int, db: Session = Depends(get_db)):
    doctor = db.get(Doctor, doctor_id)
    if doctor is None:
        raise HTTPException(status_code=404, detail=f"Врач {doctor_id} не найден")
    return doctor