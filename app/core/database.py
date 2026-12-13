# app/core/database.py
from collections.abc import Generator

from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker

from app.core.config import settings

engine = create_engine(
    settings.database_url,
    pool_pre_ping=True,
)

SessionLocal = sessionmaker[Session](
    bind=engine,
    autoflush=False,
    autocommit=False,
)


def get_db() -> Generator[Session, None, None]:
    """
    Зависимость FastAPI: выдаёт сессию на время запроса
    и гарантированно закрывает её после ответа.
    """
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()