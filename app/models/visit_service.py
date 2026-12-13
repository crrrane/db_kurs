from decimal import Decimal

from sqlalchemy import ForeignKey, Integer, Numeric
from sqlalchemy.orm import Mapped, mapped_column

from app.models.patient import Base


class VisitService(Base):
    __tablename__ = "visit_services"

    visit_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("visits.visit_id"), primary_key=True
    )
    service_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("services.service_id"), primary_key=True
    )
    quantity: Mapped[int] = mapped_column(Integer, default=1)
    price: Mapped[Decimal] = mapped_column(Numeric(10, 2))
