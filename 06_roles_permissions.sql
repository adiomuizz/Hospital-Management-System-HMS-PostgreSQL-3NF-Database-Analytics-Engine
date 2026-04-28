-- =============================================================================
-- FILE: 06_roles_permissions.sql
-- DESCRIPTION: Users, roles, grants, and Row-Level Security configuration
-- RUN ORDER: 6 of 7
-- NOTE: Run as superuser (postgres). Change passwords before deploying.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- STEP 1: Create application users
-- -----------------------------------------------------------------------------
CREATE USER nurse_mary    WITH PASSWORD 'CHANGE_ME_1';
CREATE USER dr_adeyemi    WITH PASSWORD 'CHANGE_ME_2';
CREATE USER billing_clerk WITH PASSWORD 'CHANGE_ME_3';
CREATE USER analyst_team  WITH PASSWORD 'CHANGE_ME_4';
CREATE USER dba_admin     WITH PASSWORD 'CHANGE_ME_5';


-- -----------------------------------------------------------------------------
-- STEP 2: Define roles
-- -----------------------------------------------------------------------------
CREATE ROLE role_nurse;
CREATE ROLE role_doctor;
CREATE ROLE role_billing;
CREATE ROLE role_analyst;
CREATE ROLE role_dba;


-- -----------------------------------------------------------------------------
-- STEP 3: Grant permissions per role (least-privilege)
-- -----------------------------------------------------------------------------

-- NURSES: view patients/wards/doctors; manage admissions and prescriptions
GRANT USAGE ON SCHEMA public TO role_nurse;
GRANT SELECT                ON public.patients               TO role_nurse;
GRANT SELECT, UPDATE        ON public.admissions             TO role_nurse;
GRANT SELECT, INSERT        ON public.admissions_medications TO role_nurse;
GRANT SELECT                ON public.wards                  TO role_nurse;
GRANT SELECT                ON public.medications            TO role_nurse;
GRANT SELECT                ON public.doctors                TO role_nurse;
GRANT USAGE, SELECT ON SEQUENCE admissions_medications_id_seq TO role_nurse;

-- DOCTORS: update patients; full prescription management (RLS enforced below)
GRANT USAGE ON SCHEMA public TO role_doctor;
GRANT SELECT, UPDATE                  ON public.patients               TO role_doctor;
GRANT SELECT, UPDATE                  ON public.admissions             TO role_doctor;
GRANT SELECT, INSERT, UPDATE          ON public.admissions_medications TO role_doctor;
GRANT SELECT                          ON public.medications            TO role_doctor;
GRANT SELECT                          ON public.departments            TO role_doctor;
GRANT USAGE, SELECT ON SEQUENCE public.admissions_medications_id_seq  TO role_doctor;

-- BILLING CLERKS: limited patient view; manage payments and billing fields
GRANT USAGE ON SCHEMA public TO role_billing;
GRANT SELECT, UPDATE (bill, discharge_date) ON public.admissions TO role_billing;
GRANT SELECT, INSERT, UPDATE                ON public.payments    TO role_billing;
GRANT SELECT (patient_id, full_name, phone) ON public.patients   TO role_billing;
GRANT USAGE, SELECT ON SEQUENCE public.payments_payment_id_seq   TO role_billing;

-- ANALYSTS: read-only across core tables + anonymised patient view
GRANT USAGE ON SCHEMA public TO role_analyst;
GRANT SELECT ON public.admissions  TO role_analyst;
GRANT SELECT ON public.doctors     TO role_analyst;
GRANT SELECT ON public.departments TO role_analyst;
GRANT SELECT ON public.payments    TO role_analyst;
GRANT SELECT ON public.medications TO role_analyst;
GRANT SELECT ON public.wards       TO role_analyst;
GRANT SELECT ON public.v_patients_summary   TO role_analyst;
GRANT SELECT ON public.v_patients_anonymous TO role_analyst;
GRANT USAGE, SELECT ON SEQUENCE public.admissions_admission_id_seq TO role_analyst;

-- DBAs: full administrative control
ALTER ROLE role_dba WITH CREATEDB CREATEROLE LOGIN;
GRANT ALL ON SCHEMA public                  TO role_dba;
GRANT ALL ON ALL TABLES    IN SCHEMA public TO role_dba;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO role_dba;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA public TO role_dba;

ALTER DEFAULT PRIVILEGES FOR ROLE role_dba IN SCHEMA public GRANT ALL ON TABLES    TO role_dba;
ALTER DEFAULT PRIVILEGES FOR ROLE role_dba IN SCHEMA public GRANT ALL ON SEQUENCES TO role_dba;
ALTER DEFAULT PRIVILEGES FOR ROLE role_dba IN SCHEMA public GRANT ALL ON FUNCTIONS TO role_dba;


-- -----------------------------------------------------------------------------
-- STEP 4: Assign roles to users
-- -----------------------------------------------------------------------------
GRANT role_nurse   TO nurse_mary;
GRANT role_doctor  TO dr_adeyemi;
GRANT role_billing TO billing_clerk;
GRANT role_analyst TO analyst_team;
GRANT role_dba     TO dba_admin;

ALTER USER nurse_mary    SET role role_nurse;
ALTER USER dr_adeyemi    SET role role_doctor;
ALTER USER billing_clerk SET role role_billing;
ALTER USER analyst_team  SET role role_analyst;
ALTER USER dba_admin     SET role role_dba;


-- -----------------------------------------------------------------------------
-- STEP 5: Row-Level Security — Doctors see only their own patients
-- Run as superuser (postgres)
-- -----------------------------------------------------------------------------
SET ROLE postgres;
ALTER TABLE admissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS doctor_select ON admissions;
DROP POLICY IF EXISTS doctor_update ON admissions;

-- Requires: SET LOCAL app.user_id = '<doctor_id>' at session start
CREATE POLICY doctor_select
ON admissions FOR SELECT TO role_doctor
USING (doctor_id = current_setting('app.user_id'));

CREATE POLICY doctor_update
ON admissions FOR UPDATE TO role_doctor
USING     (doctor_id = current_setting('app.user_id'))
WITH CHECK (doctor_id = current_setting('app.user_id'));


-- -----------------------------------------------------------------------------
-- CLEANUP (run only when tearing down dev/test environment):
--
-- DROP USER IF EXISTS nurse_mary, dr_adeyemi, billing_clerk, analyst_team, dba_admin;
-- DROP ROLE IF EXISTS role_nurse, role_doctor, role_billing, role_analyst, role_dba;
-- -----------------------------------------------------------------------------
