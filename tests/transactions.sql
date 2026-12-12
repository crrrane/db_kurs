\set ON_ERROR_STOP on
BEGIN;
SET LOCAL ROLE clinic_app;

SELECT doctor_id, starts_at
FROM v_schedule
WHERE status = 'свободно' AND starts_at > CURRENT_TIMESTAMP
ORDER BY starts_at, doctor_id
LIMIT 1
\gset

SELECT register_patient('DEMO-' || txid_current(), 'Тестов Андрей Иванович',
                        DATE '1992-07-12', '+70000000001', :doctor_id, :'starts_at') AS booking
\gset

SELECT p.card_number, a.appointment_id, a.status
FROM appointments a
JOIN patients p ON p.patient_id = a.patient_id
WHERE a.appointment_id = :booking;

COMMIT;

BEGIN;
CALL close_appointment(:booking, 'отменён');
COMMIT;

BEGIN;

INSERT INTO slots (doctor_id, starts_at, specialty_id, room)
VALUES (1, CURRENT_DATE - 2 + TIME '06:00', 1, 'ТЕСТ');

INSERT INTO appointments (patient_id, doctor_id, starts_at, booked_at)
VALUES (1, 1, CURRENT_DATE - 2 + TIME '06:00', CURRENT_DATE - 3)
RETURNING appointment_id AS appointment
\gset

SET LOCAL ROLE clinic_app;

SELECT finish_visit(:appointment, 'Плановый осмотр', 'Повторный контроль',
                    ARRAY[1], ARRAY[1, 7], ARRAY['Повторный осмотр']) AS visit
\gset

SELECT * FROM v_visit_bills WHERE visit_id = :visit;
SELECT pay_visit(:visit, visit_total(:visit), 'карта');
SELECT * FROM v_visit_bills WHERE visit_id = :visit;

ROLLBACK;

SELECT COUNT(*) AS remaining_visits FROM visits WHERE visit_id = :visit;
