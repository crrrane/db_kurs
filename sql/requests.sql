SELECT doctor, specialty, starts_at, room
FROM v_schedule
WHERE status = 'свободно' AND starts_at > CURRENT_TIMESTAMP
  AND specialty = 'Терапия'
ORDER BY starts_at, doctor_id
LIMIT 20;

SELECT p.card_number, a.starts_at, d.full_name AS doctor, a.status,
       v.complaints, v.conclusion,
       (SELECT string_agg(dg.code, ', ' ORDER BY dg.code)
        FROM visit_diagnoses vd
        JOIN diagnoses dg ON dg.diagnosis_id = vd.diagnosis_id
        WHERE vd.visit_id = v.visit_id) AS diagnoses,
       (SELECT string_agg(pr.description, ', ' ORDER BY pr.prescription_id)
        FROM prescriptions pr WHERE pr.visit_id = v.visit_id) AS prescriptions
FROM patients p
JOIN appointments a ON a.patient_id = p.patient_id
JOIN doctors d ON d.doctor_id = a.doctor_id
LEFT JOIN visits v ON v.appointment_id = a.appointment_id
WHERE p.card_number = 'ПК-00001'
ORDER BY a.starts_at DESC, a.appointment_id DESC;

SELECT p.card_number, p.full_name, COUNT(*) AS unpaid_visits,
       MIN(b.visited_at) AS first_debt, SUM(b.debt) AS debt
FROM v_visit_bills b
JOIN patients p ON p.patient_id = b.patient_id
WHERE b.debt > 0
GROUP BY p.patient_id
HAVING SUM(b.debt) >= 3000
ORDER BY debt DESC, p.card_number;

SELECT p.card_number, p.full_name, MAX(a.starts_at) AS last_missed
FROM patients p
JOIN appointments a ON a.patient_id = p.patient_id
WHERE a.status = 'неявка'
  AND NOT EXISTS (
      SELECT 1 FROM appointments a2
      WHERE a2.patient_id = p.patient_id AND a2.starts_at > a.starts_at
        AND a2.status IN ('записан', 'завершён')
  )
GROUP BY p.patient_id
ORDER BY last_missed DESC, p.card_number;

SELECT d.code, d.name, COUNT(*) AS visits,
       COUNT(DISTINCT a.patient_id) AS patients
FROM diagnoses d
JOIN visit_diagnoses vd ON vd.diagnosis_id = d.diagnosis_id
JOIN visits v ON v.visit_id = vd.visit_id
JOIN appointments a ON a.appointment_id = v.appointment_id
WHERE v.visited_at >= CURRENT_DATE - 30
GROUP BY d.diagnosis_id
ORDER BY visits DESC, d.code;

WITH totals AS (
    SELECT doctor_id, specialty_id, SUM(slots_total) AS slots_total,
           SUM(occupied) AS occupied, SUM(completed) AS completed, SUM(missed) AS missed
    FROM v_doctor_workload
    WHERE work_date >= (now() AT TIME ZONE 'Europe/Moscow')::date - 30
      AND work_date < (now() AT TIME ZONE 'Europe/Moscow')::date
    GROUP BY doctor_id, specialty_id
),
rates AS (
    SELECT t.*, ROUND(100.0 * occupied / slots_total, 1) AS workload_pct,
           ROUND(100.0 * completed / slots_total, 1) AS completed_pct,
           ROUND(100.0 * missed / NULLIF(occupied, 0), 1) AS missed_pct
    FROM totals t
)
SELECT sp.name AS specialty, d.full_name AS doctor, r.slots_total,
       r.occupied, r.completed, r.missed, r.workload_pct, r.completed_pct, r.missed_pct,
       RANK() OVER (PARTITION BY r.specialty_id ORDER BY r.completed_pct DESC) AS doctor_rank
FROM rates r
JOIN doctors d ON d.doctor_id = r.doctor_id
JOIN specialties sp ON sp.specialty_id = r.specialty_id
ORDER BY sp.name, doctor_rank, d.doctor_id;

WITH months AS (
    SELECT month_start, SUM(checks) AS checks, SUM(revenue) AS revenue
    FROM mv_doctor_revenue
    GROUP BY month_start
),
changes AS (
    SELECT m.*, LAG(month_start) OVER (ORDER BY month_start) AS prev_month,
           LAG(revenue) OVER (ORDER BY month_start) AS prev_revenue
    FROM months m
)
SELECT month_start, checks, revenue, ROUND(revenue / checks, 2) AS avg_check,
       CASE WHEN prev_month + INTERVAL '1 month' = month_start
            THEN ROUND(100.0 * (revenue - prev_revenue) / NULLIF(prev_revenue, 0), 1)
       END AS growth_pct,
       SUM(revenue) OVER (PARTITION BY EXTRACT(YEAR FROM month_start)
                          ORDER BY month_start) AS year_total
FROM changes
ORDER BY month_start;

WITH totals AS (
    SELECT s.service_id, s.name, COALESCE(SUM(v.units), 0) AS units,
           COALESCE(SUM(v.billed), 0) AS billed, COALESCE(SUM(v.paid), 0) AS paid
    FROM services s
    LEFT JOIN v_service_stats v ON v.service_id = s.service_id
                               AND v.visit_date >= (now() AT TIME ZONE 'Europe/Moscow')::date - 30
    GROUP BY s.service_id
)
SELECT name, units, billed, paid, billed - paid AS debt,
       ROUND(100.0 * paid / NULLIF(SUM(paid) OVER (), 0), 2) AS share_pct,
       RANK() OVER (ORDER BY units DESC) AS demand_rank
FROM totals
ORDER BY demand_rank, name;

SELECT payment_date, method, SUM(checks) AS checks, SUM(revenue) AS revenue
FROM v_revenue
GROUP BY payment_date, method
ORDER BY payment_date DESC, method;

WITH history AS (
    SELECT patient_id, doctor_id, starts_at,
           LAG(starts_at) OVER (PARTITION BY patient_id, doctor_id ORDER BY starts_at) AS last_visit
    FROM appointments
    WHERE status = 'завершён'
)
SELECT d.full_name, COUNT(*) AS visits,
       COUNT(*) FILTER (WHERE h.starts_at - h.last_visit <= INTERVAL '30 days') AS repeat_visits
FROM history h
JOIN doctors d ON d.doctor_id = h.doctor_id
GROUP BY d.doctor_id
ORDER BY repeat_visits DESC, d.full_name;