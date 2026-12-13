from datetime import datetime

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.schemas.reports import (
    DoctorWorkloadOut,
    RevenueByDoctorOut,
    RevenueByServiceOut,
    ServiceStatsOut,
)
from app.services import report_service

router = APIRouter(prefix="/reports", tags=["reports"])


@router.get("/doctor-workload", response_model=list[DoctorWorkloadOut])
def get_doctor_workload(
    db: Session = Depends(get_db),
    date_from: datetime | None = Query(None, description="Начало диапазона"),
    date_to: datetime | None = Query(None, description="Конец диапазона"),
):
    return report_service.doctor_workload(db, date_from=date_from, date_to=date_to)


@router.get("/revenue/by-service", response_model=list[RevenueByServiceOut])
def get_revenue_by_service(db: Session = Depends(get_db)):
    return report_service.revenue_by_service(db)


@router.get("/revenue/by-doctor", response_model=list[RevenueByDoctorOut])
def get_revenue_by_doctor(db: Session = Depends(get_db)):
    return report_service.revenue_by_doctor(db)


@router.get("/service-stats", response_model=list[ServiceStatsOut])
def get_service_stats(db: Session = Depends(get_db)):
    return report_service.service_stats(db)
