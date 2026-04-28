-- =============================================================================
-- FILE: 02_indexes.sql
-- DESCRIPTION: Performance indexes for high-traffic lookup columns
-- RUN ORDER: 2 of 7
-- =============================================================================

-- Admissions — most queried table; cover all common filter/join columns
CREATE INDEX idx_adm_patient ON admissions(patient_id);
CREATE INDEX idx_adm_doctor  ON admissions(doctor_id);
CREATE INDEX idx_adm_status  ON admissions(status);
CREATE INDEX idx_adm_date    ON admissions(admission_date);

-- Payments and Bills — frequently joined back to admissions
CREATE INDEX idx_adm_payment ON payments(admission_id);
CREATE INDEX idx_adm_bill    ON bills(admission_id);
