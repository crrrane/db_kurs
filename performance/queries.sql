EXPLAIN (ANALYZE, BUFFERS)
SELECT appointment_id, doctor_id, starts_at, status
FROM appointments
WHERE patient_id = 501
ORDER BY starts_at DESC, appointment_id DESC
LIMIT 20;

EXPLAIN (ANALYZE, BUFFERS)
SELECT doctor_id, COUNT(*) AS missed
FROM appointments
WHERE status = 'неявка'
  AND starts_at >= CURRENT_DATE - 210 AND starts_at < CURRENT_DATE - 180
GROUP BY doctor_id;

EXPLAIN (ANALYZE, BUFFERS)
SELECT method, COUNT(*) AS checks, SUM(amount) AS revenue
FROM payments
WHERE paid_at >= CURRENT_DATE - 180 AND paid_at < CURRENT_DATE - 173
GROUP BY method;
