from datetime import datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class PaymentCreate(BaseModel):
    visit_id: int = Field(..., gt=0)
    # amount не принимаем! Сумма вычисляется на сервере через visit_total.
    method: Literal["карта", "наличные", "СБП"]


class PaymentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    payment_id: int
    visit_id: int
    amount: Decimal
    method: str
    paid_at: datetime
