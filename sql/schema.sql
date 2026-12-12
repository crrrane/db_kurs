BEGIN;

CREATE TABLE patients (
    patient_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    card_number varchar(20) NOT NULL UNIQUE CHECK (btrim(card_number) <> ''),
    full_name text NOT NULL CHECK (btrim(full_name) <> ''),
    birth_date date NOT NULL CHECK (birth_date BETWEEN DATE '1900-01-01' AND CURRENT_DATE),
    phone varchar(12) NOT NULL CHECK (phone ~ '^[+]7[0-9]{10}$')
);

CREATE TABLE specialties (
    specialty_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE CHECK (btrim(name) <> '')
);

CREATE TABLE doctors (
    doctor_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name text NOT NULL CHECK (btrim(full_name) <> ''),
    email varchar(255) NOT NULL UNIQUE,
    specialty_id integer NOT NULL,
    CONSTRAINT fk_doctors_specialty
        FOREIGN KEY (specialty_id)
        REFERENCES specialties(specialty_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE TABLE services (
    service_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE CHECK (btrim(name) <> ''),
    price numeric(10, 2) NOT NULL CHECK (price > 0 AND price <> 'NaN')
);

CREATE TABLE diagnoses (
    diagnosis_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code varchar(10) NOT NULL UNIQUE CHECK (btrim(code) <> ''),
    name text NOT NULL CHECK (btrim(name) <> '')
);

CREATE TABLE slots (
    doctor_id integer NOT NULL,
    starts_at timestamptz NOT NULL,
    specialty_id integer NOT NULL,
    room varchar(10) NOT NULL CHECK (btrim(room) <> ''),
    CONSTRAINT pk_slots
        PRIMARY KEY (doctor_id, starts_at),
    CONSTRAINT fk_slots_doctor
        FOREIGN KEY (doctor_id)
        REFERENCES doctors(doctor_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_slots_specialty
        FOREIGN KEY (specialty_id)
        REFERENCES specialties(specialty_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT uq_slots_room
        UNIQUE (room, starts_at),
    CONSTRAINT chk_slot_time
        CHECK (isfinite(starts_at) AND EXTRACT(EPOCH FROM starts_at) % 1800 = 0)
);

CREATE TABLE appointments (
    appointment_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id integer NOT NULL,
    doctor_id integer NOT NULL,
    starts_at timestamptz NOT NULL,
    booked_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    status varchar(15) NOT NULL DEFAULT 'записан'
        CHECK (status IN ('записан', 'отменён', 'завершён', 'неявка')),
    CONSTRAINT fk_appointments_patient
        FOREIGN KEY (patient_id)
        REFERENCES patients(patient_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_appointments_slot
        FOREIGN KEY (doctor_id, starts_at)
        REFERENCES slots(doctor_id, starts_at)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT chk_booking_time
        CHECK (isfinite(booked_at) AND booked_at < starts_at)
);

CREATE UNIQUE INDEX ux_appointments_doctor_time
    ON appointments (doctor_id, starts_at) WHERE status <> 'отменён';

CREATE UNIQUE INDEX ux_appointments_patient_time
    ON appointments (patient_id, starts_at) WHERE status <> 'отменён';

CREATE TABLE visits (
    visit_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    appointment_id integer NOT NULL UNIQUE,
    visited_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    complaints text NOT NULL CHECK (btrim(complaints) <> ''),
    conclusion text NOT NULL CHECK (btrim(conclusion) <> ''),
    CONSTRAINT fk_visits_appointment
        FOREIGN KEY (appointment_id)
        REFERENCES appointments(appointment_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE TABLE visit_diagnoses (
    visit_id integer NOT NULL,
    diagnosis_id integer NOT NULL,
    CONSTRAINT pk_visit_diagnoses
        PRIMARY KEY (visit_id, diagnosis_id),
    CONSTRAINT fk_visit_diagnoses_visit
        FOREIGN KEY (visit_id)
        REFERENCES visits(visit_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_visit_diagnoses_diagnosis
        FOREIGN KEY (diagnosis_id)
        REFERENCES diagnoses(diagnosis_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE TABLE prescriptions (
    prescription_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    visit_id integer NOT NULL,
    description text NOT NULL CHECK (btrim(description) <> ''),
    CONSTRAINT fk_prescriptions_visit
        FOREIGN KEY (visit_id)
        REFERENCES visits(visit_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE TABLE visit_services (
    visit_id integer NOT NULL,
    service_id integer NOT NULL,
    quantity integer NOT NULL DEFAULT 1 CHECK (quantity BETWEEN 1 AND 100),
    price numeric(10, 2) NOT NULL CHECK (price > 0 AND price <> 'NaN'),
    CONSTRAINT pk_visit_services
        PRIMARY KEY (visit_id, service_id),
    CONSTRAINT fk_visit_services_visit
        FOREIGN KEY (visit_id)
        REFERENCES visits(visit_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_visit_services_service
        FOREIGN KEY (service_id)
        REFERENCES services(service_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE TABLE payments (
    payment_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    visit_id integer NOT NULL UNIQUE,
    amount numeric(14, 2) NOT NULL CHECK (amount > 0 AND amount <> 'NaN'),
    method varchar(15) NOT NULL CHECK (method IN ('карта', 'наличные', 'СБП')),
    paid_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT fk_payments_visit
        FOREIGN KEY (visit_id)
        REFERENCES visits(visit_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE TABLE audit_log (
    log_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name text NOT NULL,
    operation text NOT NULL,
    changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    changed_by text NOT NULL DEFAULT session_user,
    old_data jsonb,
    new_data jsonb
);

COMMIT;
