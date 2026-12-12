CREATE INDEX IF NOT EXISTS ix_appointments_patient_history
    ON appointments (patient_id, starts_at DESC, appointment_id DESC);

CREATE INDEX IF NOT EXISTS ix_appointments_missed
    ON appointments (starts_at) WHERE status = 'неявка';

CREATE INDEX IF NOT EXISTS ix_payments_paid
    ON payments (paid_at) INCLUDE (method, amount);
