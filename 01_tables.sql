-- =============================================================================
-- FILE: 01_tables.sql
-- DESCRIPTION: Core table definitions — Hospital Management System (3NF)
-- COMPATIBLE WITH: PostgreSQL 13+
-- RUN ORDER: 1 of 7
-- =============================================================================

CREATE TABLE departments (
    dept_id    CHAR(10)     PRIMARY KEY,
    dept_name  VARCHAR(100) NOT NULL UNIQUE,
    dept_head  VARCHAR(100),
    location   VARCHAR(100),
    create_at  TIMESTAMP    DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE doctors (
    doctor_id  CHAR(10)     PRIMARY KEY,
    full_name  VARCHAR(100) NOT NULL,
    dept_id    CHAR(10)     REFERENCES departments(dept_id),
    phone      VARCHAR(20),
    email      VARCHAR(100) UNIQUE,
    license_no VARCHAR(50)  UNIQUE NOT NULL
);

CREATE TABLE patients (
    patient_id    INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name     VARCHAR(100) NOT NULL,
    phone         VARCHAR(20),
    email         VARCHAR(100),
    date_of_birth DATE,
    blood_type    VARCHAR(5)   CHECK (blood_type IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    registered    TIMESTAMP    DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE wards (
    ward_id        CHAR(10)  PRIMARY KEY,
    ward_name      VARCHAR(100) NOT NULL,
    total_beds     INT NOT NULL CHECK (total_beds > 0),
    available_beds INT NOT NULL CHECK (available_beds >= 0 AND available_beds <= total_beds)
);

CREATE TABLE medications (
    med_id          CHAR(10)     PRIMARY KEY,
    drug_name       VARCHAR(100) NOT NULL,
    drug_class      VARCHAR(50),
    standard_dosage VARCHAR(50),
    unit_cost       DECIMAL(10,2) NOT NULL CHECK (unit_cost >= 0)
);

CREATE TABLE admissions (
    admission_id   INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id     INT          REFERENCES patients(patient_id),
    doctor_id      CHAR(10)     REFERENCES doctors(doctor_id),
    ward_id        CHAR(10)     REFERENCES wards(ward_id),
    bed_no         INT          NOT NULL CHECK (bed_no > 0),
    diagnosis      TEXT,
    admission_date DATE         NOT NULL DEFAULT CURRENT_DATE,
    discharge_date DATE,
    status         VARCHAR(20)  DEFAULT 'Admitted'
                                CHECK (status IN ('Admitted','Discharged','Transferred','Deceased')),
    bill           DECIMAL(10,2) DEFAULT 0 CHECK (bill >= 0)
);

CREATE TABLE admissions_medications (
    id             INT     GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    admission_id   INT     REFERENCES admissions(admission_id) ON DELETE CASCADE,
    med_id         CHAR(10) REFERENCES medications(med_id)    ON DELETE CASCADE,
    prescribed_by  CHAR(10) REFERENCES doctors(doctor_id)     ON DELETE SET NULL,
    quantity       INT     NOT NULL CHECK (quantity > 0),
    prescribed_date DATE   DEFAULT CURRENT_DATE
);

CREATE TABLE payments (
    payment_id     INT           GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    admission_id   INT           NOT NULL REFERENCES admissions(admission_id) ON DELETE CASCADE,
    amount_paid    DECIMAL(12,2) NOT NULL CHECK (amount_paid >= 0),
    payment_method VARCHAR(30)   NOT NULL
                                 CHECK (payment_method IN ('Cash','Card','Transfer','Insurance')),
    payment_date   TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    received_by    VARCHAR(100)  DEFAULT CURRENT_USER
);

CREATE TABLE bills (
    bill_id        INT           GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    admission_id   INT           UNIQUE NOT NULL REFERENCES admissions(admission_id) ON DELETE CASCADE,
    total_amount   NUMERIC(12,2) NOT NULL CHECK (total_amount >= 0),
    billing_date   DATE          NOT NULL DEFAULT CURRENT_DATE,
    payment_status VARCHAR(20)   NOT NULL DEFAULT 'Pending'
                                 CHECK (payment_status IN ('Pending','Partially Paid','Paid')),
    created_at     TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    updated_at     TIMESTAMP     DEFAULT CURRENT_TIMESTAMP
);

-- Audit log — auto-populated by triggers, do not insert manually
CREATE TABLE admission_audit (
    audit_id     INT         GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    admission_id INT,
    old_status   VARCHAR(20),
    new_status   VARCHAR(20),
    changed_at   TIMESTAMP   DEFAULT CURRENT_TIMESTAMP,
    changed_by   VARCHAR(100) DEFAULT CURRENT_USER
);

-- Ward rate table — supports dynamic daily billing per ward type
CREATE TABLE ward_rates (
    ward_id        VARCHAR(10)   PRIMARY KEY,
    daily_rate     DECIMAL(10,2) NOT NULL CHECK (daily_rate >= 0),
    effective_date DATE          NOT NULL DEFAULT CURRENT_DATE
);

-- =============================================================================
-- To drop all tables cleanly (reverse FK order):
--
-- DROP TABLE IF EXISTS bills, payments, admissions_medications,
--     admission_audit, ward_rates, admissions, medications,
--     wards, patients, doctors, departments CASCADE;
-- =============================================================================
