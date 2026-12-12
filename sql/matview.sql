BEGIN;

CREATE MATERIALIZED VIEW mv_doctor_revenue AS
SELECT date_trunc('month', payment_date::timestamp)::date AS month_start,
       doctor_id, SUM(checks) AS checks, SUM(revenue) AS revenue,
       ROUND(SUM(revenue) / SUM(checks), 2) AS avg_check
FROM v_revenue
GROUP BY 1, doctor_id
WITH DATA;

CREATE UNIQUE INDEX ux_mv_doctor_revenue
    ON mv_doctor_revenue (month_start, doctor_id);

COMMIT;
