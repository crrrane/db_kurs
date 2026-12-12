BEGIN;

CREATE VIEW v_schedule AS
SELECT s.doctor_id, d.full_name AS doctor, s.specialty_id, sp.name AS specialty,
       s.starts_at, s.room, a.appointment_id, a.patient_id,
       COALESCE(a.status, 'свободно') AS status
FROM slots s
JOIN doctors d ON d.doctor_id = s.doctor_id
JOIN specialties sp ON sp.specialty_id = s.specialty_id
LEFT JOIN appointments a ON a.doctor_id = s.doctor_id
                        AND a.starts_at = s.starts_at
                        AND a.status <> 'отменён';

CREATE VIEW v_visit_bills AS
WITH costs AS (
    SELECT visit_id, SUM(quantity * price) AS total
    FROM visit_services
    GROUP BY visit_id
)
SELECT v.visit_id, v.visited_at, a.patient_id, a.doctor_id,
       c.total, COALESCE(p.amount, 0) AS paid,
       c.total - COALESCE(p.amount, 0) AS debt, p.paid_at, p.method
FROM visits v
JOIN appointments a ON a.appointment_id = v.appointment_id
JOIN costs c ON c.visit_id = v.visit_id
LEFT JOIN payments p ON p.visit_id = v.visit_id;

CREATE VIEW v_doctor_workload AS
WITH daily AS (
    SELECT (starts_at AT TIME ZONE 'Europe/Moscow')::date AS work_date,
           doctor_id, specialty_id, COUNT(*) AS slots_total,
           COUNT(appointment_id) AS occupied,
           COUNT(*) FILTER (WHERE status = 'завершён') AS completed,
           COUNT(*) FILTER (WHERE status = 'неявка') AS missed
    FROM v_schedule
    GROUP BY 1, doctor_id, specialty_id
)
SELECT work_date, doctor_id, specialty_id, slots_total, occupied, completed, missed,
       ROUND(100.0 * occupied / slots_total, 1) AS workload_pct
FROM daily;

CREATE VIEW v_service_stats AS
SELECT (v.visited_at AT TIME ZONE 'Europe/Moscow')::date AS visit_date,
       vs.service_id, SUM(vs.quantity) AS units,
       SUM(vs.quantity * vs.price) AS billed,
       COALESCE(SUM(vs.quantity * vs.price) FILTER (WHERE p.payment_id IS NOT NULL), 0) AS paid
FROM visit_services vs
JOIN visits v ON v.visit_id = vs.visit_id
LEFT JOIN payments p ON p.visit_id = vs.visit_id
GROUP BY 1, vs.service_id;

CREATE VIEW v_revenue AS
SELECT (p.paid_at AT TIME ZONE 'Europe/Moscow')::date AS payment_date,
       a.doctor_id, p.method, COUNT(*) AS checks, SUM(p.amount) AS revenue
FROM payments p
JOIN visits v ON v.visit_id = p.visit_id
JOIN appointments a ON a.appointment_id = v.appointment_id
GROUP BY 1, a.doctor_id, p.method;

COMMIT;
