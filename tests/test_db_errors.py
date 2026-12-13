"""Проверка маппинга IntegrityError -> HTTP.

Запуск: pytest tests/test_db_errors.py -v

Поднимаем отдельное FastAPI-приложение с _probe-роутером,
продовый app.main не трогаем.
"""
from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy.exc import IntegrityError

from app.core.exceptions import integrity_error_handler
from tests._probe_errors import router as probe_router

app = FastAPI()
app.add_exception_handler(IntegrityError, integrity_error_handler)
app.include_router(probe_router)

client = TestClient(app)


def test_unique_violation_returns_409():
    resp = client.get("/_probe/unique")
    assert resp.status_code == 409
    assert resp.json()["detail"] == "Конфликт: запись уже существует"


def test_fk_violation_returns_422():
    resp = client.get("/_probe/fk")
    assert resp.status_code == 422
    assert resp.json()["detail"] == "Нарушение ссылочной целостности"


def test_check_violation_returns_422():
    resp = client.get("/_probe/check")
    assert resp.status_code == 422
    assert resp.json()["detail"] == "Нарушено бизнес-правило"


def test_trigger_raise_returns_422():
    resp = client.get("/_probe/trigger")
    assert resp.status_code == 422
    assert "Проверьте сумму" in resp.json()["db_message"]
