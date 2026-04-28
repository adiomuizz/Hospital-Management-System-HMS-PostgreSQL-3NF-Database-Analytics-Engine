-- =============================================================================
-- FILE: 07_sample_data.sql
-- DESCRIPTION: Generates realistic seed data for development and testing.
--              Adjust the `scale` CTE values to control record volumes.
-- RUN ORDER: 7 of 7
-- WARNING: Full-scale generation (1M patients, 100K admissions) may take
--          several minutes. Reduce scale values for faster local testing.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Departments (10)
-- -----------------------------------------------------------------------------
INSERT INTO departments (dept_id, dept_name, dept_head, location)
SELECT
    'D' || LPAD(gs::text, 3, '0'),
    'Dept_' || gs,
    'Dr_Head_' || gs,
    'Block_' || gs
FROM generate_series(1, 10) gs;


-- -----------------------------------------------------------------------------
-- Wards (50) — random bed counts between 50 and 100
-- -----------------------------------------------------------------------------
INSERT INTO wards (ward_id, ward_name, total_beds, available_beds)
SELECT
    'W' || LPAD(gs::text, 3, '0'),
    'Ward_' || gs,
    total_beds,
    GREATEST(0, total_beds - (random() * 10)::int)
FROM (
    SELECT gs, 50 + (random() * 50)::int AS total_beds
    FROM generate_series(1, 50) AS gs
) sub;


-- -----------------------------------------------------------------------------
-- Doctors (1,000) — distributed across departments randomly
-- -----------------------------------------------------------------------------
INSERT INTO doctors (doctor_id, full_name, dept_id, phone, email, license_no)
SELECT
    'DOC' || LPAD(gs::text, 4, '0'),
    'Dr_' || gs,
    (SELECT dept_id FROM departments ORDER BY random() LIMIT 1),
    '080' || (10000000 + gs),
    'doc' || gs || '@hospital.ng',
    'LIC' || gs
FROM generate_series(1, 1000) gs;


-- -----------------------------------------------------------------------------
-- Medications (200) — five drug classes, random costs
-- -----------------------------------------------------------------------------
INSERT INTO medications (med_id, drug_name, drug_class, standard_dosage, unit_cost)
SELECT
    'M' || LPAD(gs::text, 4, '0'),
    'Drug_' || gs,
    (ARRAY['Antibiotic','Painkiller','Antimalarial','Antiviral','Vaccine'])[1 + (random() * 4)::int],
    (100 + random() * 900)::int || 'mg',
    ROUND((50 + random() * 5000)::numeric, 2)
FROM generate_series(1, 200) gs;


-- -----------------------------------------------------------------------------
-- Patients (1,000,000 default — reduce scale for testing)
-- -----------------------------------------------------------------------------
WITH params AS (SELECT 1000000 AS scale)
INSERT INTO patients (full_name, phone, email, date_of_birth, blood_type)
SELECT
    'Patient_' || gs,
    '080' || (10000000 + gs),
    'p' || gs || '@mail.ng',
    CASE
        WHEN random() < 0.20 THEN DATE '2010-01-01' + (random() * 4000)::int   -- children
        WHEN random() < 0.60 THEN DATE '1985-01-01' + (random() * 10000)::int  -- adults
        ELSE                       DATE '1960-01-01' + (random() * 12000)::int  -- elderly
    END,
    (ARRAY['O+','A+','B+','AB+','O-','A-','B-','AB-'])[1 + (random() * 7)::int]
FROM generate_series(1, (SELECT scale FROM params)) gs;


-- -----------------------------------------------------------------------------
-- Admissions (100,000 default — uses free-bed logic to avoid double-booking)
-- -----------------------------------------------------------------------------
WITH params AS (SELECT 100000 AS scale),

available_beds AS (
    SELECT w.ward_id, gs.bed_no
    FROM wards w
    CROSS JOIN generate_series(1, 100) AS gs(bed_no)
),

used_beds AS (
    SELECT ward_id, bed_no FROM admissions WHERE status = 'Admitted'
),

free_beds AS (
    SELECT ab.ward_id, ab.bed_no
    FROM available_beds ab
    LEFT JOIN used_beds ub ON ab.ward_id = ub.ward_id AND ab.bed_no = ub.bed_no
    WHERE ub.bed_no IS NULL
),

patients_sample AS (
    SELECT patient_id, ROW_NUMBER() OVER (ORDER BY patient_id) AS rn FROM patients
),

doctors_sample AS (
    SELECT doctor_id, ROW_NUMBER() OVER (ORDER BY doctor_id) AS rn FROM doctors
),

counts AS (
    SELECT
        (SELECT COUNT(*) FROM patients_sample) AS patient_count,
        (SELECT COUNT(*) FROM doctors_sample)  AS doctor_count
),

random_assignments AS (
    SELECT
        fb.ward_id,
        fb.bed_no,
        FLOOR(random() * c.patient_count + 1)::INT AS patient_rn,
        FLOOR(random() * c.doctor_count  + 1)::INT AS doctor_rn
    FROM free_beds fb
    CROSS JOIN counts c
),

final_data AS (
    SELECT
        ps.patient_id,
        ds.doctor_id,
        ra.ward_id,
        ra.bed_no,
        CASE
            WHEN random() < 0.40 THEN 'Malaria'
            WHEN random() < 0.60 THEN 'Typhoid'
            WHEN random() < 0.75 THEN 'Respiratory Infection'
            WHEN random() < 0.85 THEN 'Hypertension'
            WHEN random() < 0.93 THEN 'Diabetes'
            ELSE 'Fracture'
        END AS diagnosis,
        CURRENT_DATE - (random() * 730)::INT AS admission_date,
        ROUND((
            CASE
                WHEN random() < 0.40 THEN  20000 + random() *  30000
                WHEN random() < 0.60 THEN  30000 + random() *  40000
                WHEN random() < 0.75 THEN  40000 + random() *  60000
                WHEN random() < 0.85 THEN  50000 + random() *  80000
                WHEN random() < 0.93 THEN  60000 + random() * 100000
                ELSE                        80000 + random() * 150000
            END
        )::NUMERIC, 2) AS bill,
        CASE
            WHEN random() < 0.70 THEN 'Discharged'
            WHEN random() < 0.90 THEN 'Admitted'
            ELSE 'Transferred'
        END AS status
    FROM random_assignments ra
    JOIN patients_sample ps ON ps.rn = ra.patient_rn
    JOIN doctors_sample  ds ON ds.rn = ra.doctor_rn
)

INSERT INTO admissions (patient_id, doctor_id, ward_id, bed_no, diagnosis, admission_date, discharge_date, status, bill)
SELECT
    patient_id, doctor_id, ward_id, bed_no, diagnosis, admission_date,
    CASE
        WHEN status IN ('Discharged', 'Transferred')
        THEN admission_date + (1 + (random() * 29)::INT)
        ELSE NULL
    END,
    status, bill
FROM final_data;


-- -----------------------------------------------------------------------------
-- Admission Medications (up to 150,000 records)
-- -----------------------------------------------------------------------------
WITH params AS (SELECT 100000 AS scale),
base AS (
    SELECT a.admission_id, meds.med_id, docs.doctor_id
    FROM admissions a
    CROSS JOIN LATERAL (SELECT med_id    FROM medications ORDER BY random() LIMIT 1) meds
    CROSS JOIN LATERAL (SELECT doctor_id FROM doctors     ORDER BY random() LIMIT 1) docs
)
INSERT INTO admissions_medications (admission_id, med_id, prescribed_by, quantity)
SELECT admission_id, med_id, doctor_id, 1 + (random() * 5)::int
FROM base
LIMIT (SELECT (scale * 1.5)::INT FROM params);


-- -----------------------------------------------------------------------------
-- Payments (5,000 random admissions)
-- -----------------------------------------------------------------------------
INSERT INTO payments (admission_id, amount_paid, payment_method, payment_date, received_by)
SELECT
    a.admission_id,
    ROUND((RANDOM() * 499000 + 1000)::NUMERIC, 2),
    (ARRAY['Cash','Card','Transfer','Insurance'])[FLOOR(RANDOM() * 4 + 1)],
    NOW() - (RANDOM() * INTERVAL '365 days'),
    'Staff_' || FLOOR(RANDOM() * 20 + 1)
FROM (
    SELECT admission_id FROM admissions ORDER BY RANDOM() LIMIT 5000
) a;


-- -----------------------------------------------------------------------------
-- Bills for all discharged admissions
-- -----------------------------------------------------------------------------
INSERT INTO bills (admission_id, total_amount, billing_date, payment_status)
SELECT
    a.admission_id,
    ROUND((
        CASE
            WHEN a.diagnosis ILIKE '%Surgery%'      THEN  50000 + random() * 150000
            WHEN a.diagnosis ILIKE '%Fracture%'     THEN  30000 + random() *  80000
            WHEN a.diagnosis ILIKE '%Malaria%'      THEN   5000 + random() *  15000
            WHEN a.diagnosis ILIKE '%Hypertension%' THEN  10000 + random() *  25000
            ELSE                                            8000 + random() *  40000
        END
    )::numeric, 2),
    a.discharge_date::date,
    'Pending'
FROM admissions a
LEFT JOIN bills b ON a.admission_id = b.admission_id
WHERE a.status = 'Discharged'
  AND a.discharge_date IS NOT NULL
  AND b.admission_id IS NULL;


-- Insert payments for unpaid discharged admissions
WITH unpaid_discharged AS (
    SELECT b.admission_id, b.total_amount
    FROM bills b
    LEFT JOIN payments p ON b.admission_id = p.admission_id
    WHERE p.admission_id IS NULL
)
INSERT INTO payments (admission_id, amount_paid, payment_method)
SELECT
    admission_id,
    ROUND((total_amount *
        CASE
            WHEN random() < 0.50 THEN 1.00
            WHEN random() < 0.85 THEN 0.50
            ELSE 0.00
        END)::numeric, 2),
    CASE
        WHEN random() < 0.50 THEN 'Cash'
        WHEN random() < 0.80 THEN 'Transfer'
        WHEN random() < 0.95 THEN 'Card'
        ELSE 'Insurance'
    END
FROM unpaid_discharged
WHERE total_amount > 0;


-- Update bill payment statuses
UPDATE bills b
SET payment_status = CASE
    WHEN p.amount_paid >= b.total_amount THEN 'Paid'
    WHEN p.amount_paid  > 0             THEN 'Partially Paid'
    ELSE 'Pending'
END
FROM payments p
WHERE b.admission_id = p.admission_id;
