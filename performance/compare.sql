\set ON_ERROR_STOP on
BEGIN;
SET LOCAL TIME ZONE 'Europe/Moscow';

DROP INDEX ix_appointments_patient_history;
DROP INDEX ix_appointments_missed;
DROP INDEX ix_payments_paid;

\ir queries.sql
\echo До оптимизации
\ir queries.sql
\ir queries.sql
\ir queries.sql

\ir ../sql/indexes.sql
\ir queries.sql
\echo После оптимизации
\ir queries.sql
\ir queries.sql
\ir queries.sql

SELECT indexrelname, pg_size_pretty(pg_relation_size(indexrelid)) AS size
FROM pg_stat_user_indexes
WHERE indexrelname IN ('ix_appointments_patient_history', 'ix_appointments_missed', 'ix_payments_paid')
ORDER BY indexrelname;
ROLLBACK;
