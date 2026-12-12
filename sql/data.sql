BEGIN;

SET LOCAL TIME ZONE 'Europe/Moscow';

INSERT INTO doctor_specialties (doctor_id, specialty_id)
VALUES (2, 1), (6, 1);

INSERT INTO services (name, price)
VALUES ('Приём терапевта', 1500),
       ('Приём кардиолога', 2200),
       ('Приём невролога', 2000),
       ('Приём офтальмолога', 1900),
       ('ЭКГ', 850),
       ('Проверка остроты зрения', 500),
       ('Забор крови', 350);

INSERT INTO diagnoses (code, name)
VALUES ('J06.9', 'Острая инфекция верхних дыхательных путей'),
       ('I10', 'Эссенциальная гипертензия'),
       ('G43.0', 'Мигрень без ауры'),
       ('H52.1', 'Миопия'),
       ('R53', 'Недомогание и утомляемость');

WITH names AS (
    SELECT ARRAY['Орлов', 'Сидоров', 'Морозов', 'Зайцев', 'Крылов', 'Лебедев',
                 'Громов', 'Белов', 'Волков', 'Денисов', 'Сергеев', 'Титов'] AS surnames,
           ARRAY['Иван', 'Мария', 'Егор', 'Дарья', 'Максим', 'Анна', 'Павел', 'Инна'] AS first_names,
           ARRAY['Иванов', 'Петров', 'Сергеев', 'Олегов', 'Андреев'] AS middle_names
)
INSERT INTO patients (card_number, full_name, birth_date, phone)
SELECT 'ПК-' || lpad((n + 1)::text, 5, '0'),
       surnames[n % 12 + 1] || CASE WHEN n / 12 % 2 = 1 THEN 'а ' ELSE ' ' END ||
       first_names[n / 12 % 8 + 1] || ' ' || middle_names[n / 96 + 1] ||
       CASE WHEN n / 12 % 2 = 1 THEN 'на' ELSE 'ич' END,
       DATE '1950-01-01' + n * 173 % 19200,
       '+7000' || lpad((n + 1)::text, 7, '0')
FROM generate_series(0, 479) AS t(n)
CROSS JOIN names;

INSERT INTO slots (doctor_id, starts_at, specialty_id, room)
SELECT d.doctor_id, (CURRENT_DATE + n) + TIME '09:00' + k * INTERVAL '30 minutes',
       CASE WHEN d.doctor_id IN (2, 6) AND n % 5 = 0 THEN 1 ELSE (d.doctor_id - 1) % 4 + 1 END,
       (100 + d.doctor_id)::text
FROM doctors d
CROSS JOIN generate_series(-100, 14) AS t(n)
CROSS JOIN generate_series(0, 11) AS h(k)
WHERE EXTRACT(ISODOW FROM CURRENT_DATE + n) <= 5 AND n <> 0
ORDER BY n, k, d.doctor_id;

WITH schedule AS (
    SELECT doctor_id, starts_at,
           ROW_NUMBER() OVER (ORDER BY starts_at, doctor_id) AS n
    FROM slots
)
INSERT INTO appointments (patient_id, doctor_id, starts_at, booked_at)
SELECT (n * 37 + n / 97) % 480 + 1, doctor_id, starts_at,
       starts_at - (n % 6 + 1) * INTERVAL '1 day'
FROM schedule
WHERE n % 7 <> 0 AND starts_at < CURRENT_DATE + INTERVAL '6 days'
ORDER BY n;

UPDATE appointments SET status = 'отменён' WHERE appointment_id % 11 = 0;

UPDATE appointments
SET status = 'неявка'
WHERE appointment_id % 13 = 0 AND status = 'записан' AND starts_at < CURRENT_DATE;

INSERT INTO visits (appointment_id, visited_at, complaints, conclusion)
SELECT a.appointment_id, a.starts_at + INTERVAL '5 minutes',
       (ARRAY['Кашель, насморк', 'Колебания давления', 'Приступы головной боли', 'Снижение зрения'])[s.specialty_id],
       (ARRAY['Признаки ОРВИ', 'Повышение АД', 'Мигрень без ауры', 'Близорукость'])[s.specialty_id]
FROM appointments a
JOIN slots s USING (doctor_id, starts_at)
WHERE a.status = 'записан' AND a.starts_at < CURRENT_DATE
ORDER BY a.appointment_id;

INSERT INTO visit_diagnoses (visit_id, diagnosis_id)
SELECT v.visit_id, s.specialty_id
FROM visits v
JOIN appointments a USING (appointment_id)
JOIN slots s USING (doctor_id, starts_at);

INSERT INTO visit_diagnoses (visit_id, diagnosis_id)
SELECT visit_id, 5 FROM visits WHERE visit_id % 17 = 0;

INSERT INTO prescriptions (visit_id, description)
SELECT visit_id, (ARRAY['Повторный осмотр через неделю', 'Вести дневник давления',
                        'Вести дневник головной боли', 'Подбор очков'])[diagnosis_id]
FROM visit_diagnoses WHERE diagnosis_id < 5 AND visit_id % 9 <> 0;

INSERT INTO visit_services (visit_id, service_id, quantity, price)
SELECT v.visit_id, s.service_id, 1, s.price
FROM visit_diagnoses v
JOIN services s ON s.service_id = v.diagnosis_id
WHERE v.diagnosis_id < 5;

UPDATE services SET price = 1700 WHERE service_id = 1;

UPDATE visit_services vs
SET price = s.price
FROM visits v, services s
WHERE vs.visit_id = v.visit_id AND vs.service_id = s.service_id
  AND s.service_id = 1 AND v.visited_at >= CURRENT_DATE - 30;

INSERT INTO visit_services (visit_id, service_id, quantity, price)
SELECT v.visit_id, s.service_id, 1, s.price
FROM visit_diagnoses v
JOIN services s ON (v.diagnosis_id = 2 AND s.service_id = 5)
                OR (v.diagnosis_id = 4 AND s.service_id = 6)
WHERE v.visit_id % 3 <> 0;

INSERT INTO payments (visit_id, amount, method, paid_at)
SELECT visit_id, visit_total(visit_id), (ARRAY['карта', 'наличные', 'СБП'])[visit_id % 3 + 1],
       visited_at + INTERVAL '25 minutes'
FROM visits WHERE visit_id % 10 <> 0;

COMMIT;
