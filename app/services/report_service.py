from datetime import datetime
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.appointment import Appointment
from app.models.doctor import Doctor
from app.models.payment import Payment
from app.models.service import Service
from app.models.visit import Visit
from app.models.visit_service import VisitService


def doctor_workload(
    db: Session,
    *,
    date_from: datetime | None = None,
    date_to: datetime | None = None,
) -> list[dict]:
    """Загрузка врачей: сколько всего приёмов, завершённых, неявок, отмен."""
    stmt = (
        select(
            Doctor.doctor_id,
            Doctor.full_name.label("doctor_name"),
            func.count(Appointment.appointment_id).label("total_appointments"),
            func.count(Appointment.appointment_id)
            .filter(Appointment.status == "завершён")
            .label("completed"),
            func.count(Appointment.appointment_id)
            .filter(Appointment.status == "неявка")
            .label("missed"),
            func.count(Appointment.appointment_id)
            .filter(Appointment.status == "отменён")
            .label("cancelled"),
            func.min(Appointment.starts_at).label("first_appointment"),
            func.max(Appointment.starts_at).label("last_appointment"),
        )
        .join(Appointment, Appointment.doctor_id == Doctor.doctor_id)
        .group_by(Doctor.doctor_id, Doctor.full_name)
        .order_by(func.count(Appointment.appointment_id).desc())
    )
    if date_from:
        stmt = stmt.where(Appointment.starts_at >= date_from)
    if date_to:
        stmt = stmt.where(Appointment.starts_at <= date_to)

    rows = db.execute(stmt).all()
    return [row._mapping for row in rows]


def revenue_by_service(db: Session) -> list[dict]:
    """Выручка по услугам: сколько раз оказана, сумма."""
    stmt = (
        select(
            Service.service_id,
            Service.name.label("service_name"),
            func.count(VisitService.visit_id).label("times_provided"),
            func.sum(VisitService.quantity).label("total_quantity"),
            func.sum(VisitService.price * VisitService.quantity).label("total_revenue"),
        )
        .join(VisitService, VisitService.service_id == Service.service_id)
        .group_by(Service.service_id, Service.name)
        .order_by(func.sum(VisitService.price * VisitService.quantity).desc())
    )
    rows = db.execute(stmt).all()
    return [row._mapping for row in rows]


def revenue_by_doctor(db: Session) -> list[dict]:
    """Выручка по врачам: через визиты -> платежи."""
    stmt = (
        select(
            Doctor.doctor_id,
            Doctor.full_name.label("doctor_name"),
            func.count(func.distinct(Visit.visit_id)).label("visits_count"),
            func.sum(Payment.amount).label("total_revenue"),
        )
        .join(Appointment, Appointment.doctor_id == Doctor.doctor_id)
        .join(Visit, Visit.appointment_id == Appointment.appointment_id)
        .join(Payment, Payment.visit_id == Visit.visit_id)
        .group_by(Doctor.doctor_id, Doctor.full_name)
        .order_by(func.sum(Payment.amount).desc())
    )
    rows = db.execute(stmt).all()
    return [row._mapping for row in rows]


def service_stats(db: Session) -> list[dict]:
    """Статистика по услугам: количество, средняя/мин/макс цена."""
    stmt = (
        select(
            Service.service_id,
            Service.name.label("service_name"),
            func.count(VisitService.visit_id).label("times_provided"),
            func.avg(VisitService.price).label("avg_price"),
            func.min(VisitService.price).label("min_price"),
            func.max(VisitService.price).label("max_price"),
        )
        .join(VisitService, VisitService.service_id == Service.service_id)
        .group_by(Service.service_id, Service.name)
        .order_by(func.count(VisitService.visit_id).desc())
    )
    rows = db.execute(stmt).all()
    return [row._mapping for row in rows]
