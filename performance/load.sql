\set ON_ERROR_STOP on
\if :{?days}
\else
\set days 1100
\endif
\ir ../install.sql

BEGIN;

SET LOCAL TIME ZONE 'Europe/Moscow';

INSERT INTO patients (card_number, full_name, birth_date, phone)
SELECT 'Т-' || n, 'Пациент ' || n, DATE '1955-01-01' + n % 15000,
       '+7001' || lpad(n::text, 7, '0')
FROM generate_series(1, 15000) AS t(n);

INSERT INTO slots (doctor_id, starts_at, specialty_id, room)
SELECT d.doctor_id, CURRENT_DATE - 100 - n + TIME '08:00' + k * INTERVAL '30 minutes',
       (d.doctor_id - 1) % 4 + 1, (100 + d.doctor_id)::text
FROM doctors d
CROSS JOIN generate_series(1, :days) AS t(n)
CROSS JOIN generate_series(0, 17) AS h(k)
WHERE EXTRACT(ISODOW FROM CURRENT_DATE - 100 - n) <= 5;

WITH history AS (
    SELECT doctor_id, starts_at, ROW_NUMBER() OVER (ORDER BY starts_at, doctor_id) AS n
    FROM slots
    WHERE starts_at < CURRENT_DATE - 100
)
INSERT INTO appointments (patient_id, doctor_id, starts_at, booked_at)
SELECT 481 + (n * 97 + n / 523) % 15000, doctor_id, starts_at, starts_at - INTERVAL '2 days'
FROM history;

UPDATE appointments
SET status = CASE WHEN appointment_id % 3 = 0 THEN 'отменён' ELSE 'неявка' END
WHERE starts_at < CURRENT_DATE - 100 AND appointment_id % 10 = 0;

INSERT INTO visits (appointment_id, visited_at, complaints, conclusion)
SELECT appointment_id, starts_at + INTERVAL '4 minutes', 'Повторный приём', 'Контроль состояния'
FROM appointments
WHERE starts_at < CURRENT_DATE - 100 AND status = 'записан';

INSERT INTO visit_diagnoses (visit_id, diagnosis_id)
SELECT v.visit_id, s.specialty_id
FROM visits v
JOIN appointments a USING (appointment_id)
JOIN slots s USING (doctor_id, starts_at)
WHERE v.visited_at < CURRENT_DATE - 100;

INSERT INTO visit_services (visit_id, service_id, price)
SELECT vd.visit_id, vd.diagnosis_id, CASE WHEN vd.diagnosis_id = 1 THEN 1500 ELSE s.price END
FROM visit_diagnoses vd
JOIN visits v USING (visit_id)
JOIN services s ON s.service_id = vd.diagnosis_id
WHERE v.visited_at < CURRENT_DATE - 100;

INSERT INTO payments (visit_id, amount, method, paid_at)
SELECT visit_id, visit_total(visit_id), (ARRAY['карта', 'наличные', 'СБП'])[visit_id % 3 + 1],
       visited_at + INTERVAL '25 minutes'
FROM visits
WHERE visited_at < CURRENT_DATE - 100 AND visit_id % 17 <> 0;

COMMIT;

\ir ../sql/refresh.sql
VACUUM ANALYZE appointments;
VACUUM ANALYZE payments;

SELECT (SELECT COUNT(*) FROM appointments) AS appointments,
       (SELECT COUNT(*) FROM visits) AS visits,
       (SELECT COUNT(*) FROM payments) AS payments;
