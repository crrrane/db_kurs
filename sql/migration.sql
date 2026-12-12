BEGIN;

CREATE TABLE IF NOT EXISTS doctor_specialties (
    doctor_id integer NOT NULL,
    specialty_id integer NOT NULL,
    CONSTRAINT pk_doctor_specialties
        PRIMARY KEY (doctor_id, specialty_id),
    CONSTRAINT fk_doctor_specialties_doctor
        FOREIGN KEY (doctor_id)
        REFERENCES doctors(doctor_id)
        ON DELETE CASCADE ON UPDATE RESTRICT,
    CONSTRAINT fk_doctor_specialties_specialty
        FOREIGN KEY (specialty_id)
        REFERENCES specialties(specialty_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
);

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'doctors'
          AND column_name = 'specialty_id'
    ) THEN
        INSERT INTO doctor_specialties (doctor_id, specialty_id)
        SELECT doctor_id, specialty_id FROM doctors
        UNION
        SELECT doctor_id, specialty_id FROM slots
        ON CONFLICT DO NOTHING;

        ALTER TABLE slots DROP CONSTRAINT fk_slots_doctor;
        ALTER TABLE slots DROP CONSTRAINT fk_slots_specialty;
        ALTER TABLE slots ADD CONSTRAINT fk_slots_doctor_specialty
            FOREIGN KEY (doctor_id, specialty_id)
            REFERENCES doctor_specialties(doctor_id, specialty_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT;

        ALTER TABLE doctors DROP COLUMN specialty_id;
    END IF;
END $$;

COMMIT;
