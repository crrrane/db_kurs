from datetime import datetime
from decimal import Decimal

from pydantic import BaseModel


class DoctorWorkloadOut(BaseModel):
    doctor_id: int
    doctor_name: str
    total_appointments: int
    completed: int
    missed: int
    cancelled: int
    first_appointment: datetime | None
    last_appointment: datetime | None


class RevenueByServiceOut(BaseModel):
    service_id: int
    service_name: str
    times_provided: int
    total_quantity: int
    total_revenue: Decimal


class RevenueByDoctorOut(BaseModel):
    doctor_id: int
    doctor_name: str
    visits_count: int
    total_revenue: Decimal


class ServiceStatsOut(BaseModel):
    service_id: int
    service_name: str
    times_provided: int
    avg_price: Decimal
    min_price: Decimal
    max_price: Decimal
