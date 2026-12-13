# Clinic API — информационная система поликлиники

Учебный проект по базам данных: REST API для поликлиники на FastAPI + PostgreSQL.

## Быстрый старт

### 1. Запуск базы данных
docker compose up -d db

Проверка, что БД доступна:
docker compose exec db psql -U postgres -d clinic -c "SELECT 1;"

### 2. Виртуальное окружение
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

### 3. Запуск API
fastapi dev app/main.py

Swagger UI: http://127.0.0.1:8000/docs

### 4. Тесты
pytest tests/ -v

## Стек

- Python 3.12
- FastAPI — REST API
- PostgreSQL 16 — СУБД
- SQLAlchemy 2.x — ORM
- Pydantic 2 — валидация
- psycopg 3 — драйвер
- pytest — тестирование
- Docker Compose — инфраструктура

## Архитектура

app/
  api/routes/   — HTTP-эндпоинты (роутеры)
  core/         — конфиг, БД, обработка ошибок
  models/       — ORM-модели (SQLAlchemy)
  schemas/      — Pydantic-схемы (валидация)
  services/     — бизнес-логика
  main.py       — точка входа

Слои: API -> Service -> Model/Schema -> DB.

## Что реализовано

### Бизнес-сценарии

| N | Сценарий | Эндпоинты | Статус |
|---|---|---|---|
| 1 | Запись пациента к врачу | GET /patients, GET /doctors, GET /slots, POST /appointments | Готово |
| 2 | Проведение визита | POST /visits, GET /appointments/{id} | Готово |
| 3 | Оплата услуг | POST /payments | Готово |
| 4 | Аналитика | GET /reports/* | Готово |

### Эндпоинты

Пациенты
- GET /patients — список (фильтр search, сортировка, пагинация)
- GET /patients/{id} — один пациент

Врачи
- GET /doctors — список (фильтр search, сортировка, пагинация)
- GET /doctors/{id} — один врач

Слоты
- GET /slots — список слотов с JOIN (врач, специальность, is_free)
  - Фильтры: doctor_id, specialty_id, date_from, date_to, only_free

Записи на приём
- POST /appointments — создать запись (201, 409 при занятом слоте, 422 при невалидных данных)
- GET /appointments — список (фильтры: patient_id, doctor_id, status, date_from, date_to)
- GET /appointments/{id} — одна запись

Визиты
- POST /visits — создать визит (триггер complete_appointment меняет статус записи на завершён)

Платежи
- POST /payments — создать платёж (сумма вычисляется через visit_total, не доверяем клиенту)

Отчёты
- GET /reports/doctor-workload — загрузка врачей (JOIN + GROUP BY + FILTER)
- GET /reports/revenue/by-service — выручка по услугам
- GET /reports/revenue/by-doctor — выручка по врачам (JOIN 4 таблиц)
- GET /reports/service-stats — статистика цен (avg/min/max)

### Обработка ошибок БД

Глобальный handler (app/core/exceptions.py) мапит SQLSTATE в HTTP:

| SQLSTATE | HTTP | Описание |
|---|---|---|
| 23505 | 409 | Unique violation (запись уже есть) |
| 23503 | 422 | Foreign key violation |
| 23514 | 422 | Check violation / RAISE EXCEPTION в триггере |
| прочее | 500 | Ошибка БД |

Тесты: tests/test_db_errors.py — 4/4 passed.

### Особенности реализации

- Бизнес-логика в БД: триггеры complete_appointment (автосмена статуса), check_payment (проверка суммы), check_visit_service (запрет изменения оплаченных услуг), аудит appointments/payments.
- Безопасность денег: сумма платежа вычисляется на сервере через visit_total, клиент не может её подделать.
- Валидация: Pydantic-схемы + CHECK-ограничения в БД (двойная защита).
- SQL-инъекции: исключены — SQLAlchemy использует bind-параметры.

## Тесты

Все тесты:
pytest tests/ -v

Только обработка ошибок БД:
pytest tests/test_db_errors.py -v

Покрыто:
- Обработка ошибок БД (4 кейса: unique, FK, check, триггер)
- GET-эндпоинты (в планах)
- POST-сценарии (в планах)

## Примеры запросов

Записаться к врачу:
curl -X POST http://127.0.0.1:8000/appointments -H "Content-Type: application/json" -d "{\"patient_id\": 1, \"doctor_id\": 2, \"starts_at\": \"2026-12-14T09:00:00+03:00\"}"

Найти свободные слоты:
curl "http://127.0.0.1:8000/slots?only_free=true&doctor_id=2"

Создать визит:
curl -X POST http://127.0.0.1:8000/visits -H "Content-Type: application/json" -d "{\"appointment_id\": 6264, \"complaints\": \"Головная боль\", \"conclusion\": \"ОРВИ\"}"

Оплатить услуги:
curl -X POST http://127.0.0.1:8000/payments -H "Content-Type: application/json" -d "{\"visit_id\": 4909, \"method\": \"карта\"}"

Отчёт по загрузке врачей:
curl "http://127.0.0.1:8000/reports/doctor-workload?date_from=2026-01-01T00:00:00Z"

## Что осталось (для Участника 1 / полировка)

- PUT/DELETE для полного CRUD (пациенты, врачи, записи)
- GET /visits — список визитов (для полноты)
- Docker Compose для FastAPI (единый запуск)
- Тесты на GET-эндпоинты и POST-сценарии
- Тестовая БД (conftest.py) — изоляция тестов

## Команда

- Участник 1 — PostgreSQL: схема, ограничения, триггеры, аудит, оптимизация.
- Участник 2 — Python/FastAPI: API, ORM, бизнес-сценарии, тесты.

## Лицензия

Учебный проект. Свободное использование.
