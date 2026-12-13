# app/api/routes/patients.py
from fastapi import APIRouter, Depends, Query, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.models.patient import Patient
from app.schemas.patient import PatientOut

router = APIRouter(prefix="/patients", tags=["patients"])

ALLOWED_ORDER = {"patient_id", "card_number", "full_name", "birth_date", "phone"}


@router.get("", response_model=list[PatientOut])
def list_patients(
    db: Session = Depends(get_db),
    limit: int = Query(20, ge=1, le=100),
    offset: int = Query(0, ge=0),
    order_by: str = Query("patient_id"),
    search: str | None = Query(None, description="Поиск по ФИО (подстрока)"),
):
    if order_by not in ALLOWED_ORDER:
        order_by = "patient_id"

    stmt = select(Patient)
    if search:
        stmt = stmt.where(Patient.full_name.ilike(f"%{search}%"))

    stmt = (
        stmt.order_by(getattr(Patient, order_by))
        .limit(limit)
        .offset(offset)
    )
    return db.scalars(stmt).all()

@router.get("/{patient_id}", response_model=PatientOut)
def get_patient(patient_id: int, db: Session = Depends(get_db)):
    patient = db.get(Patient, patient_id)
    if patient is None:
        raise HTTPException(status_code=404, detail=f"Пациент {patient_id} не найден")
    return patient