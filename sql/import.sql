BEGIN;

CREATE TABLE import_errors (
    error_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    batch_name text NOT NULL,
    row_number integer NOT NULL,
    error_code text NOT NULL,
    reason text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE PROCEDURE import_patients(p_batch_name text, p_rows jsonb)
LANGUAGE plpgsql
AS $$
DECLARE
    r record;
BEGIN
    IF jsonb_typeof(p_rows) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Ожидается массив пациентов' USING ERRCODE = '22023';
    END IF;

    FOR r IN
        SELECT value, ordinality FROM jsonb_array_elements(p_rows) WITH ORDINALITY
    LOOP
        BEGIN
            IF (r.value ->> 'birth_date') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
                RAISE EXCEPTION 'Нужна дата в формате ГГГГ-ММ-ДД' USING ERRCODE = '22007';
            END IF;

            INSERT INTO patients (card_number, full_name, birth_date, phone)
            VALUES (r.value ->> 'card_number', r.value ->> 'full_name',
                    (r.value ->> 'birth_date')::date, r.value ->> 'phone');
        EXCEPTION
            WHEN integrity_constraint_violation OR data_exception THEN
                INSERT INTO import_errors (batch_name, row_number, error_code, reason)
                VALUES (p_batch_name, r.ordinality, SQLSTATE, SQLERRM);
        END;
    END LOOP;
END $$;

COMMIT;
