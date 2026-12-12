BEGIN;

CREATE FUNCTION save_changes()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    INSERT INTO audit_log (table_name, operation, old_data, new_data)
    VALUES (TG_TABLE_NAME, TG_OP, to_jsonb(OLD), to_jsonb(NEW));

    RETURN NULL;
END $$;

CREATE TRIGGER tr_appointments_audit
AFTER INSERT OR UPDATE OR DELETE ON appointments
FOR EACH ROW EXECUTE FUNCTION save_changes();

CREATE TRIGGER tr_payments_audit
AFTER INSERT OR UPDATE OR DELETE ON payments
FOR EACH ROW EXECUTE FUNCTION save_changes();

CREATE FUNCTION check_appointment()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'записан' THEN
            RAISE EXCEPTION 'Новая запись должна быть активной' USING ERRCODE = '23514';
        END IF;
    ELSIF OLD.status <> 'записан'
       OR (NEW.patient_id, NEW.doctor_id, NEW.starts_at, NEW.booked_at, NEW.appointment_id)
          IS DISTINCT FROM
          (OLD.patient_id, OLD.doctor_id, OLD.starts_at, OLD.booked_at, OLD.appointment_id)
       OR (NEW.status = 'завершён' AND NOT EXISTS (
               SELECT 1 FROM visits WHERE appointment_id = OLD.appointment_id
           ))
       OR (NEW.status = 'неявка' AND NEW.starts_at + INTERVAL '30 minutes' > clock_timestamp()) THEN
        RAISE EXCEPTION 'Недопустимое изменение записи' USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END $$;

CREATE TRIGGER tr_check_appointment
BEFORE INSERT OR UPDATE ON appointments
FOR EACH ROW EXECUTE FUNCTION check_appointment();

CREATE FUNCTION complete_appointment()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE appointments
    SET status = 'завершён'
    WHERE appointment_id = NEW.appointment_id
      AND status = 'записан'
      AND starts_at <= NEW.visited_at
      AND NEW.visited_at <= clock_timestamp();

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Запись недоступна для приёма' USING ERRCODE = '23514';
    END IF;

    RETURN NULL;
END $$;

CREATE TRIGGER tr_complete_appointment
AFTER INSERT ON visits
FOR EACH ROW EXECUTE FUNCTION complete_appointment();

CREATE FUNCTION visit_total(p_visit_id integer)
RETURNS numeric
LANGUAGE sql STABLE
AS $$
    SELECT COALESCE(SUM(price * quantity), 0)
    FROM visit_services
    WHERE visit_id = p_visit_id;
$$;

CREATE FUNCTION check_payment()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.amount <> visit_total(NEW.visit_id)
       OR NEW.paid_at > clock_timestamp()
       OR NEW.paid_at < (SELECT visited_at FROM visits WHERE visit_id = NEW.visit_id) THEN
        RAISE EXCEPTION 'Проверьте сумму или дату оплаты' USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END $$;

CREATE TRIGGER tr_check_payment
BEFORE INSERT OR UPDATE ON payments
FOR EACH ROW EXECUTE FUNCTION check_payment();

CREATE FUNCTION check_visit_service()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM payments
        WHERE visit_id IN (OLD.visit_id, NEW.visit_id)
    ) THEN
        RAISE EXCEPTION 'Услуги оплаченного приёма нельзя изменить' USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END $$;

CREATE TRIGGER tr_check_visit_service
BEFORE INSERT OR UPDATE OR DELETE ON visit_services
FOR EACH ROW EXECUTE FUNCTION check_visit_service();

CREATE FUNCTION book_appointment(p_patient_id integer, p_doctor_id integer, p_starts_at timestamptz)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    v_appointment_id integer;
BEGIN
    INSERT INTO appointments (patient_id, doctor_id, starts_at)
    VALUES (p_patient_id, p_doctor_id, p_starts_at)
    RETURNING appointment_id INTO v_appointment_id;

    RETURN v_appointment_id;
END $$;

CREATE FUNCTION register_patient(p_card_number text, p_full_name text, p_birth_date date,
                                 p_phone text, p_doctor_id integer, p_starts_at timestamptz)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    v_patient_id integer;
BEGIN
    INSERT INTO patients (card_number, full_name, birth_date, phone)
    VALUES (p_card_number, p_full_name, p_birth_date, p_phone)
    RETURNING patient_id INTO v_patient_id;

    RETURN book_appointment(v_patient_id, p_doctor_id, p_starts_at);
END $$;

CREATE PROCEDURE close_appointment(p_appointment_id integer, p_status text)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    UPDATE appointments
    SET status = p_status
    WHERE appointment_id = p_appointment_id
      AND status = 'записан'
      AND (p_status = 'неявка' OR (p_status = 'отменён' AND starts_at > clock_timestamp()));

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Нельзя закрыть запись с указанным статусом' USING ERRCODE = '23514';
    END IF;
END $$;

CREATE FUNCTION finish_visit(p_appointment_id integer, p_complaints text, p_conclusion text,
                             p_diagnoses integer[], p_services integer[], p_prescriptions text[])
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    v_visit_id integer;
BEGIN
    IF COALESCE(cardinality(p_diagnoses), 0) = 0 OR COALESCE(cardinality(p_services), 0) = 0 THEN
        RAISE EXCEPTION 'Укажите диагноз и услугу' USING ERRCODE = '23514';
    END IF;

    INSERT INTO visits (appointment_id, complaints, conclusion)
    VALUES (p_appointment_id, p_complaints, p_conclusion)
    RETURNING visit_id INTO v_visit_id;

    INSERT INTO visit_diagnoses (visit_id, diagnosis_id)
    SELECT v_visit_id, diagnosis_id
    FROM unnest(p_diagnoses) AS d(diagnosis_id);

    INSERT INTO prescriptions (visit_id, description)
    SELECT v_visit_id, description
    FROM unnest(p_prescriptions) AS p(description);

    IF array_position(p_services, NULL) IS NOT NULL THEN
        RAISE EXCEPTION 'Пустой код услуги' USING ERRCODE = '23502';
    END IF;

    INSERT INTO visit_services (visit_id, service_id, quantity, price)
    SELECT v_visit_id, t.service_id, COUNT(*), s.price
    FROM unnest(p_services) AS t(service_id)
    JOIN services s ON s.service_id = t.service_id
    GROUP BY t.service_id, s.price;

    IF (SELECT COALESCE(SUM(quantity), 0) FROM visit_services WHERE visit_id = v_visit_id)
       <> cardinality(p_services) THEN
        RAISE EXCEPTION 'Услуга не найдена' USING ERRCODE = '23503';
    END IF;

    RETURN v_visit_id;
END $$;

CREATE FUNCTION pay_visit(p_visit_id integer, p_amount numeric, p_method text)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    v_payment_id integer;
BEGIN
    IF p_amount <> ROUND(p_amount, 2) THEN
        RAISE EXCEPTION 'Сумму указывают с точностью до копейки' USING ERRCODE = '23514';
    END IF;

    INSERT INTO payments (visit_id, amount, method)
    VALUES (p_visit_id, p_amount, p_method)
    RETURNING payment_id INTO v_payment_id;

    RETURN v_payment_id;
END $$;

COMMIT;
