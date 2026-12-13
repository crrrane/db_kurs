from sqlalchemy.orm import Session

from app.models.visit import Visit


def create_visit(
    db: Session,
    *,
    appointment_id: int,
    complaints: str,
    conclusion: str,
) -> Visit:
    """Создаёт визит. Триггер complete_appointment сам переведёт
    запись в статус 'завершён'.

    Ошибки БД (409 при дубле, 422 при нарушении правил) ловит
    глобальный IntegrityError handler.
    """
    visit = Visit(
        appointment_id=appointment_id,
        complaints=complaints,
        conclusion=conclusion,
    )
    db.add(visit)
    db.commit()
    db.refresh(visit)
    return visit
