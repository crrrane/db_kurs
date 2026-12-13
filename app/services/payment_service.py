from decimal import Decimal

from sqlalchemy import select, text
from sqlalchemy.orm import Session

from app.models.payment import Payment


def get_visit_total(db: Session, visit_id: int) -> Decimal:
    """Считает сумму услуг визита через SQL-функцию visit_total."""
    total = db.execute(
        text("SELECT visit_total(:vid)"), {"vid": visit_id}
    ).scalar_one()
    return total


def create_payment(
    db: Session,
    *,
    visit_id: int,
    method: str,
) -> Payment:
    """Создаёт платёж на точную сумму услуг визита.

    Сумма вычисляется на сервере (не доверяем клиенту).
    Триггер check_payment дополнительно проверит сумму и дату.
    """
    amount = get_visit_total(db, visit_id)
    if amount <= 0:
        raise ValueError("У визита нет услуг — платёж невозможен")

    payment = Payment(
        visit_id=visit_id,
        amount=amount,
        method=method,
    )
    db.add(payment)
    db.commit()
    db.refresh(payment)
    return payment
