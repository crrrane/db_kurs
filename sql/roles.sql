BEGIN;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'clinic_app') THEN
        CREATE ROLE clinic_app LOGIN;
    END IF;
END $$;

REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO clinic_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON patients, doctors, specialties, doctor_specialties,
    diagnoses, services, slots TO clinic_app;
GRANT SELECT ON appointments, visits, visit_diagnoses, prescriptions,
    visit_services, payments, v_schedule, v_visit_bills, v_doctor_workload,
    v_revenue, v_service_stats, mv_doctor_revenue TO clinic_app;
GRANT EXECUTE ON FUNCTION book_appointment(integer, integer, timestamptz),
    register_patient(text, text, date, text, integer, timestamptz),
    finish_visit(integer, text, text, integer[], integer[], text[]),
    pay_visit(integer, numeric, text), visit_total(integer) TO clinic_app;
GRANT EXECUTE ON PROCEDURE close_appointment(integer, text) TO clinic_app;

COMMIT;
