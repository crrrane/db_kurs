from fastapi import Request
from fastapi.responses import JSONResponse
from sqlalchemy.exc import IntegrityError


def _pg_detail(exc: IntegrityError) -> tuple[str | None, str | None]:
    """Возвращает (sqlstate, message) из IntegrityError или (None, None).

    psycopg 3: код в orig.sqlstate / orig.diag.sqlstate
    psycopg 2: код в orig.pgcode
    """
    orig = getattr(exc, "orig", None)
    if orig is None:
        return None, None

    diag = getattr(orig, "diag", None)
    sqlstate = (
        getattr(orig, "sqlstate", None)
        or getattr(orig, "pgcode", None)
        or (getattr(diag, "sqlstate", None) if diag else None)
    )
    message = getattr(diag, "message_primary", None) if diag else None
    return sqlstate, message


async def integrity_error_handler(request: Request, exc: IntegrityError):
    """Глобальный обработчик IntegrityError.

    Маппинг SQLSTATE:
      - 23505 (unique_violation)      -> 409 Conflict
      - 23503 (foreign_key_violation) -> 422 Unprocessable Entity
      - 23514 (check_violation)       -> 422 (бизнес-правило / триггер)
      - прочее                        -> 500
    """
    sqlstate, message = _pg_detail(exc)

    if sqlstate == "23505":
        return JSONResponse(
            status_code=409,
            content={"detail": "Конфликт: запись уже существует", "db_message": message},
        )
    if sqlstate == "23503":
        return JSONResponse(
            status_code=422,
            content={"detail": "Нарушение ссылочной целостности", "db_message": message},
        )
    if sqlstate == "23514":
        return JSONResponse(
            status_code=422,
            content={"detail": "Нарушено бизнес-правило", "db_message": message},
        )

    return JSONResponse(
        status_code=500,
        content={"detail": "Ошибка базы данных", "sqlstate": sqlstate, "db_message": message},
    )
