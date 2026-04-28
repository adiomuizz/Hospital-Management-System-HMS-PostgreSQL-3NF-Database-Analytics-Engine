-- =============================================================================
-- FILE: 05_views.sql
-- DESCRIPTION: 13 operational and analytical reporting views
-- RUN ORDER: 5 of 7
-- =============================================================================

-- 1. Daily Bed Occupancy
--    Shows per-ward utilisation rates and active patient counts in real time.
CREATE VIEW v_daily_bed_occupancy AS
SELECT
    w.ward_name,
    w.total_beds,
    w.available_beds                                                            AS free_beds,
    (w.total_beds - w.available_beds)                                           AS occupied_beds,
    ROUND(((w.total_beds - w.available_beds)::DECIMAL / w.total_beds) * 100, 2) AS occupancy_rate,
    COUNT(a.admission_id)                                                       AS active_patients
FROM wards w
LEFT JOIN admissions a ON w.ward_id = a.ward_id AND a.status = 'Admitted'
GROUP BY w.ward_id, w.ward_name, w.total_beds, w.available_beds;


-- 2. Monthly Admissions and Discharges by Ward
CREATE VIEW v_monthly_admissions AS
SELECT
    w.ward_name,
    EXTRACT(YEAR  FROM a.admission_date)             AS year,
    EXTRACT(MONTH FROM a.admission_date)             AS month,
    COUNT(CASE WHEN a.status = 'Admitted'   THEN 1 END) AS admissions,
    COUNT(CASE WHEN a.status = 'Discharged' THEN 1 END) AS discharges
FROM admissions a
JOIN wards w ON a.ward_id = w.ward_id
GROUP BY w.ward_name, year, month
ORDER BY year, month, w.ward_name;


-- 3. Top 5 Most Prescribed Medications
CREATE VIEW v_top_medications AS
SELECT
    m.drug_name,
    COUNT(*) AS times_prescribed
FROM admissions_medications am
JOIN medications m ON am.med_id = m.med_id
GROUP BY m.drug_name
ORDER BY times_prescribed DESC
LIMIT 5;


-- 4. Average Length of Stay by Diagnosis
CREATE VIEW v_avg_length_of_stay AS
SELECT
    diagnosis,
    ROUND(AVG(discharge_date - admission_date), 2) AS avg_days_stay
FROM admissions
WHERE discharge_date IS NOT NULL
GROUP BY diagnosis
ORDER BY avg_days_stay DESC;


-- 5. Revenue by Department
CREATE OR REPLACE VIEW v_revenue_by_department AS
SELECT
    d.dept_name,
    SUM(b.total_amount) AS total_revenue
FROM admissions a
JOIN doctors     doc ON a.doctor_id  = doc.doctor_id
JOIN departments d   ON doc.dept_id  = d.dept_id
JOIN bills       b   ON a.admission_id = b.admission_id
WHERE a.status = 'Discharged'
GROUP BY d.dept_name
ORDER BY total_revenue DESC;


-- 6. Patient Demographics (birth year × blood type)
CREATE VIEW v_patient_demographics AS
SELECT
    EXTRACT(YEAR FROM date_of_birth) AS birth_year,
    blood_type,
    COUNT(*)                         AS patient_count
FROM patients
GROUP BY birth_year, blood_type
ORDER BY birth_year, blood_type;


-- 7. Daily Medication Usage (today only)
CREATE OR REPLACE VIEW v_daily_medication_usage AS
SELECT
    m.drug_name,
    COUNT(*)         AS total_doses,
    SUM(am.quantity) AS total_quantity
FROM admissions_medications am
JOIN medications m ON am.med_id = m.med_id
WHERE am.prescribed_date = CURRENT_DATE
GROUP BY m.drug_name
ORDER BY total_doses DESC;


-- 8. Monthly Revenue Summary
CREATE OR REPLACE VIEW v_monthly_revenue AS
SELECT
    EXTRACT(YEAR  FROM a.discharge_date)                       AS year,
    EXTRACT(MONTH FROM a.discharge_date)                       AS month,
    COUNT(CASE WHEN a.status = 'Discharged' THEN 1 END)        AS discharges,
    SUM(a.bill)                                                AS total_revenue,
    SUM(p.amount_paid)                                         AS total_payments,
    SUM(a.bill) - COALESCE(SUM(p.amount_paid), 0)             AS outstanding_balance,
    ROUND(COALESCE(SUM(p.amount_paid), 0) * 100
          / NULLIF(SUM(a.bill), 0), 1)                        AS payment_rate
FROM admissions a
LEFT JOIN payments p ON a.admission_id = p.admission_id
WHERE a.status = 'Discharged'
GROUP BY year, month
ORDER BY year, month DESC;


-- 9. Doctor Performance Dashboard
CREATE OR REPLACE VIEW v_doctor_performance AS
SELECT
    d.doctor_id,
    d.full_name                                          AS doctor_name,
    dept.dept_name                                       AS department,
    COUNT(a.admission_id)                                AS total_patients,
    COUNT(CASE WHEN a.status = 'Discharged' THEN 1 END) AS discharged_patients,
    ROUND(AVG(a.bill), 2)                                AS avg_bill,
    ROUND(AVG(a.discharge_date - a.admission_date), 2)   AS avg_length_of_stay
FROM doctors d
JOIN departments dept ON d.dept_id      = dept.dept_id
LEFT JOIN admissions a ON d.doctor_id   = a.doctor_id
GROUP BY d.doctor_id, d.full_name, dept.dept_name;


-- 10. Department KPI Scorecard
CREATE OR REPLACE VIEW v_department_kpis AS
SELECT
    dept.dept_name                                                                 AS department,
    COUNT(DISTINCT d.doctor_id)                                                    AS total_doctors,
    COUNT(DISTINCT a.admission_id)                                                 AS total_admissions,
    COUNT(DISTINCT CASE WHEN a.status = 'Discharged' THEN a.admission_id END)     AS total_discharges,
    ROUND(AVG(a.bill), 2)                                                          AS avg_bill,
    ROUND(AVG(a.discharge_date - a.admission_date), 2)                             AS avg_length_of_stay,
    ROUND(COUNT(DISTINCT CASE WHEN a.status = 'Discharged' THEN a.admission_id END)
          * 100.0 / NULLIF(COUNT(DISTINCT a.admission_id), 0), 1)                 AS discharge_rate
FROM departments dept
JOIN doctors d   ON dept.dept_id  = d.dept_id
LEFT JOIN admissions a ON d.doctor_id = a.doctor_id
GROUP BY dept.dept_name
ORDER BY total_admissions DESC;


-- 11. Patients with Longest Stays (Top 10)
CREATE OR REPLACE VIEW v_longest_stays AS
SELECT
    p.patient_id,
    p.full_name                           AS patient_name,
    a.diagnosis,
    a.admission_date,
    a.discharge_date,
    (a.discharge_date - a.admission_date) AS length_of_stay
FROM patients p
JOIN admissions a ON p.patient_id = a.patient_id
WHERE a.status = 'Discharged'
ORDER BY length_of_stay DESC
LIMIT 10;


-- 12. Revenue by Ward
CREATE OR REPLACE VIEW v_revenue_by_ward AS
SELECT
    w.ward_name,
    SUM(a.bill) AS total_revenue
FROM wards w
JOIN admissions a ON w.ward_id = a.ward_id
WHERE a.status = 'Discharged'
GROUP BY w.ward_name
ORDER BY total_revenue DESC;


-- 13. Patient Readmission Risk Flags
CREATE OR REPLACE VIEW v_readmission_flags AS
WITH admission_history AS (
    SELECT
        patient_id,
        COUNT(*)                           AS total_admissions,
        MAX(admission_date)                AS last_admission_date,
        CURRENT_DATE - MAX(discharge_date) AS days_since_last_discharge
    FROM admissions
    WHERE discharge_date IS NOT NULL
    GROUP BY patient_id
)
SELECT
    p.patient_id,
    p.full_name                          AS patient_name,
    ah.total_admissions,
    ah.last_admission_date,
    ah.days_since_last_discharge,
    CASE
        WHEN ah.total_admissions >= 3 AND ah.days_since_last_discharge <= 30  THEN 'High Risk'
        WHEN ah.total_admissions >= 2 AND ah.days_since_last_discharge <= 90  THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS readmission_risk
FROM patients p
JOIN admission_history ah ON p.patient_id = ah.patient_id
ORDER BY ah.total_admissions DESC, ah.days_since_last_discharge ASC;


-- 14. Full Patient Summary (for authorised roles)
CREATE VIEW v_patients_summary AS
SELECT
    p.patient_id,
    p.full_name,
    p.date_of_birth,
    EXTRACT(YEAR FROM p.date_of_birth)::INT AS birth_year,
    p.blood_type,
    p.phone,
    p.email,
    p.registered,
    COUNT(a.admission_id)                   AS total_admissions,
    MAX(a.admission_date)                   AS last_admission_date,
    SUM(COALESCE(a.bill, 0))               AS total_billed
FROM patients p
LEFT JOIN admissions a ON p.patient_id = a.patient_id
GROUP BY p.patient_id, p.full_name, p.date_of_birth,
         p.blood_type, p.phone, p.email, p.registered;


-- 15. Anonymised Patient View (safe for analysts — no PII)
CREATE VIEW v_patients_anonymous AS
SELECT
    p.patient_id,
    'Patient_' || p.patient_id              AS patient_alias,
    EXTRACT(YEAR FROM p.date_of_birth)      AS birth_year,
    p.blood_type,
    EXTRACT(YEAR FROM p.registered)         AS registration_year
FROM patients p;
