from concurrent.futures import ThreadPoolExecutor
from time import monotonic, sleep

import psycopg


def reserve(connection, patient, moment):
    return connection.execute(
        "SELECT book_appointment(%s, 1, %s)", (patient, moment)
    ).fetchone()[0]


def check(first, second, patient, other, commit):
    moment = first.execute("""
        SELECT COALESCE(MAX(starts_at) + INTERVAL '30 minutes', CURRENT_DATE + 60)
        FROM slots WHERE room = 'TEST-RACE'
    """).fetchone()[0]
    first.execute("""
        INSERT INTO slots (doctor_id, starts_at, specialty_id, room)
        VALUES (1, %s, 1, 'TEST-RACE')
    """, (moment,))
    first.commit()
    for connection in (first, second):
        connection.execute("SET LOCAL ROLE clinic_app")
        connection.execute("SET LOCAL lock_timeout = '10s'")
        free = connection.execute("""
            SELECT status = 'свободно' FROM v_schedule
            WHERE doctor_id = 1 AND starts_at = %s
        """, (moment,)).fetchone()[0]
        if not free:
            raise RuntimeError("Время занято до начала проверки")

    reserve(first, patient, moment)
    with ThreadPoolExecutor(max_workers=1) as pool:
        result = pool.submit(reserve, second, other, moment)
        try:
            until = monotonic() + 5
            while monotonic() < until:
                blocked = first.execute(
                    "SELECT pg_backend_pid() = ANY(pg_blocking_pids(%s))",
                    (second.info.backend_pid,)
                ).fetchone()[0]
                if blocked:
                    break
                sleep(0.02)
            else:
                raise RuntimeError("Ожидание блокировки не обнаружено")

            if commit:
                first.commit()
            else:
                first.rollback()
        finally:
            first.rollback()

        try:
            result.result()
        except psycopg.errors.UniqueViolation as error:
            second.rollback()
            if not commit or error.diag.constraint_name != "ux_appointments_doctor_time":
                raise
            print("COMMIT первой транзакции. Вторая дождалась решения и получила 23505")
        else:
            if commit:
                raise RuntimeError("Двойная запись")
            second.commit()
            print("ROLLBACK первой транзакции. Вторая заняла время")

    rows = first.execute("""
        SELECT patient_id FROM appointments
        WHERE doctor_id = 1 AND starts_at = %s AND status <> 'отменён'
    """, (moment,)).fetchall()
    if rows != [(patient if commit else other,)]:
        raise RuntimeError("Нарушена уникальность записи")
    print("Осталась одна запись пациента", rows[0][0])
    first.commit()


with psycopg.connect() as a, psycopg.connect() as b:
    check(a, b, 1, 2, True)
    check(b, a, 2, 1, True)
    check(a, b, 1, 2, False)
