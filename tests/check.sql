\set ON_ERROR_STOP on
BEGIN;
SET LOCAL TIME ZONE 'Europe/Moscow';
SET LOCAL plpgsql.check_asserts = on;

DO $$
BEGIN
    ASSERT (SELECT COUNT(*) FROM doctor_specialties WHERE specialty_id = (doctor_id - 1) % 4 + 1
            AND doctor_id <= 8) = 8, 'Потеряны специальности';
    ASSERT (SELECT COUNT(*) FROM appointments) >= 1000;
    ASSERT NOT EXISTS (
        SELECT 1 FROM appointments a LEFT JOIN visits v USING (appointment_id)
        WHERE (a.status = 'завершён') <> (v.visit_id IS NOT NULL)
    );
    ASSERT (SELECT SUM(amount) FROM payments) = (SELECT SUM(paid) FROM v_service_stats);
    ASSERT (SELECT COUNT(DISTINCT price) FROM visit_services WHERE service_id = 1) >= 2;
    RAISE NOTICE 'Миграция, история тарифов и сверка оплат пройдены';
END $$;

CALL import_patients('Проверка', '[
    {"card_number":"A-1","full_name":"Иванов Иван","birth_date":"1980-10-12","phone":"+70001234567"},
    {"card_number":"A-1","full_name":"Иванов Иван","birth_date":"1980-10-12","phone":"+70001234567"},
    {"card_number":"A-2","full_name":"Соколова Инна","birth_date":"1981-02-30","phone":"+70001234568"},
    {"card_number":"A-3","full_name":"Ильин Пётр","birth_date":"1981-02-28","phone":"+70001234569"}
]');

DO $$
BEGIN
    ASSERT (SELECT COUNT(*) FROM patients WHERE card_number IN ('A-1', 'A-3')) = 2;
    ASSERT (SELECT COUNT(*) FROM import_errors WHERE batch_name = 'Проверка') = 2;
    ASSERT EXISTS (SELECT 1 FROM import_errors WHERE batch_name = 'Проверка'
                   AND row_number = 2 AND error_code = '23505');
    RAISE NOTICE 'Пакетная загрузка прошла проверку';
END $$;

SET LOCAL ROLE clinic_app;

DO $$
DECLARE
    t timestamptz := CURRENT_DATE + 40 + TIME '10:00';
    a integer;
BEGIN
    INSERT INTO patients (card_number, full_name, birth_date, phone)
    VALUES ('T-0', 'Тест Тестов', DATE '1990-01-01', '+70000000000');
    UPDATE patients SET phone = '+70000000001' WHERE card_number = 'T-0';
    ASSERT (SELECT phone FROM patients WHERE card_number = 'T-0') = '+70000000001';
    DELETE FROM patients WHERE card_number = 'T-0';
    ASSERT NOT EXISTS (SELECT 1 FROM patients WHERE card_number = 'T-0');

    INSERT INTO slots (doctor_id, starts_at, specialty_id, room)
    VALUES (1, t, 1, 'Т1'), (2, t, 2, 'Т2');

    BEGIN
        INSERT INTO slots (doctor_id, starts_at, specialty_id, room)
        VALUES (1, t + INTERVAL '15 minutes', 1, 'Т3');
        RAISE EXCEPTION 'Неверная сетка';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO slots (doctor_id, starts_at, specialty_id, room)
        VALUES (3, t, 1, 'Т3');
        RAISE EXCEPTION 'Чужая специальность';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;

    a := register_patient('T-1', 'Тест Тестов', DATE '1990-01-01', '+70000000000', 1, t);
    ASSERT EXISTS (SELECT 1 FROM appointments WHERE appointment_id = a AND status = 'записан');

    BEGIN
        PERFORM register_patient('T-2', 'Тест Тестов', DATE '1990-01-01', '+70000000000', 1, t);
        RAISE EXCEPTION 'Двойное бронирование';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    ASSERT NOT EXISTS (SELECT 1 FROM patients WHERE card_number = 'T-2');

    BEGIN
        PERFORM finish_visit(a, 'Жалобы', 'Осмотр', ARRAY[1], ARRAY[1], NULL);
        RAISE EXCEPTION 'Приём из будущего';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    CALL close_appointment(a, 'отменён');
    PERFORM book_appointment(1, 1, t);
    BEGIN
        PERFORM book_appointment(1, 2, t);
        RAISE EXCEPTION 'Пациент занят';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        DELETE FROM patients WHERE patient_id = 1;
        RAISE EXCEPTION 'Потеря истории';
    EXCEPTION WHEN foreign_key_violation OR restrict_violation THEN NULL;
    END;

    BEGIN
        DELETE FROM payments;
        RAISE EXCEPTION 'Лишние права';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    RAISE NOTICE 'CRUD, права, ограничения, отмена и откат регистрации проверены';
END $$;

RESET ROLE;

INSERT INTO doctors (full_name, email) VALUES ('Контрольный врач', 'test@example.org');
INSERT INTO doctor_specialties (doctor_id, specialty_id)
SELECT doctor_id, 1 FROM doctors WHERE email = 'test@example.org';

INSERT INTO slots (doctor_id, starts_at, specialty_id, room)
SELECT doctor_id, CURRENT_DATE - 1 + t, 1, 'К1'
FROM doctors
CROSS JOIN (VALUES (TIME '09:00'), (TIME '09:30')) AS h(t)
WHERE email = 'test@example.org';

INSERT INTO appointments (patient_id, doctor_id, starts_at, booked_at)
SELECT 1, s.doctor_id, s.starts_at, s.starts_at - INTERVAL '1 day'
FROM slots s JOIN doctors d USING (doctor_id)
WHERE d.email = 'test@example.org' AND s.starts_at::time = TIME '09:00';

INSERT INTO services (name, price) VALUES ('Тестовая услуга', 300);

SET LOCAL ROLE clinic_app;

DO $$
DECLARE
    d integer := (SELECT doctor_id FROM doctors WHERE email = 'test@example.org');
    a integer := (SELECT appointment_id FROM appointments WHERE doctor_id = d);
    s integer := (SELECT service_id FROM services WHERE name = 'Тестовая услуга');
    v integer;
BEGIN
    BEGIN
        PERFORM finish_visit(a, 'Осмотр', 'Контроль', ARRAY[1, -1], ARRAY[s], NULL);
        RAISE EXCEPTION 'Принят отсутствующий диагноз';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    ASSERT NOT EXISTS (SELECT 1 FROM visits WHERE appointment_id = a);
    ASSERT (SELECT status FROM appointments WHERE appointment_id = a) = 'записан';

    BEGIN
        PERFORM finish_visit(a, 'Осмотр', 'Контроль', ARRAY[1], ARRAY[s, -1], NULL);
        RAISE EXCEPTION 'Частичное сохранение услуг';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    ASSERT NOT EXISTS (SELECT 1 FROM visits WHERE appointment_id = a);
    ASSERT (SELECT status FROM appointments WHERE appointment_id = a) = 'записан';

    v := finish_visit(a, 'Осмотр', 'Контроль', ARRAY[1, 5], ARRAY[s, s], ARRAY['Повторный осмотр']);
    ASSERT (SELECT COUNT(*) FROM visit_diagnoses WHERE visit_id = v) = 2;
    ASSERT (SELECT COUNT(*) FROM prescriptions WHERE visit_id = v) = 1;
    ASSERT (SELECT debt FROM v_visit_bills WHERE visit_id = v) = 600;
    UPDATE services SET price = 500 WHERE service_id = s;
    ASSERT visit_total(v) = 600;

    BEGIN
        PERFORM pay_visit(v, 599, 'карта');
        RAISE EXCEPTION 'Неверная сумма';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    PERFORM pay_visit(v, 600, 'карта');
    BEGIN
        PERFORM pay_visit(v, 600, 'карта');
        RAISE EXCEPTION 'Двойная оплата';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    ASSERT (SELECT debt FROM v_visit_bills WHERE visit_id = v) = 0;
    ASSERT (SELECT workload_pct = 50 AND completed = 1 FROM v_doctor_workload WHERE doctor_id = d);
    ASSERT (SELECT checks = 1 AND revenue = 600 FROM v_revenue WHERE doctor_id = d);
    ASSERT (SELECT units = 2 AND paid = 600 AND billed = 600 FROM v_service_stats WHERE service_id = s);
    ASSERT NOT EXISTS (SELECT 1 FROM mv_doctor_revenue WHERE doctor_id = d);
    RAISE NOTICE 'Визит, откат, оплата и контрольные отчёты проверены';
END $$;

RESET ROLE;
REFRESH MATERIALIZED VIEW mv_doctor_revenue;

DO $$
DECLARE
    d integer := (SELECT doctor_id FROM doctors WHERE email = 'test@example.org');
    a integer := (SELECT appointment_id FROM appointments WHERE doctor_id = d);
    v integer := (SELECT visit_id FROM visits WHERE appointment_id = a);
BEGIN
    ASSERT (SELECT revenue FROM mv_doctor_revenue WHERE doctor_id = d) = 600;
    ASSERT (SELECT COUNT(*) FROM audit_log WHERE table_name = 'appointments'
            AND (new_data ->> 'appointment_id')::integer = a AND operation = 'UPDATE'
            AND old_data ->> 'status' = 'записан' AND new_data ->> 'status' = 'завершён') = 1;
    ASSERT EXISTS (SELECT 1 FROM audit_log WHERE table_name = 'payments' AND operation = 'INSERT'
                   AND (new_data ->> 'visit_id')::integer = v AND old_data IS NULL);
    BEGIN
        DELETE FROM visit_services WHERE visit_id = v;
        RAISE EXCEPTION 'Изменён оплаченный приём';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    RAISE NOTICE 'Обновление сводки, аудит и защита оплаченных услуг проверены';
END $$;

ROLLBACK;
