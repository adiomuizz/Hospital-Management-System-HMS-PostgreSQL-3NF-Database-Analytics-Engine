-- =============================================================================
-- FILE: 04_triggers.sql
-- DESCRIPTION: Trigger functions and trigger definitions
-- RUN ORDER: 4 of 7 (after 01_tables.sql)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- TRIGGER 1: trg_check_discharge
-- FIRES:     BEFORE UPDATE on admissions
-- PURPOSE:   Prevents setting status = 'Discharged' unless a bill > 0 exists.
--            Protects against revenue loss from unbilled discharges.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION check_discharge()
RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
    IF  NEW.status = 'Discharged'
    AND OLD.status IS DISTINCT FROM NEW.status
    AND COALESCE(NEW.bill, 0) <= 0 THEN
        RAISE EXCEPTION 'Cannot discharge patient without generating a bill';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_check_discharge
BEFORE UPDATE ON admissions
FOR EACH ROW
EXECUTE FUNCTION check_discharge();


-- -----------------------------------------------------------------------------
-- TRIGGER 2: trg_admission_audit
-- FIRES:     AFTER UPDATE on admissions
-- PURPOSE:   Appends a row to admission_audit whenever admission status changes.
--            Provides a full, immutable history of every status transition.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION log_admission_audit()
RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO admission_audit (admission_id, old_status, new_status, changed_at, changed_by)
    VALUES (NEW.admission_id, OLD.status, NEW.status, CURRENT_TIMESTAMP, CURRENT_USER);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_admission_audit
AFTER UPDATE ON admissions
FOR EACH ROW
EXECUTE FUNCTION log_admission_audit();


-- -----------------------------------------------------------------------------
-- TRIGGER 3: trg_bed_occupancy (INSERT audit)
-- FIRES:     AFTER INSERT on admissions
-- PURPOSE:   Logs every new admission into admission_audit with old_status = NULL,
--            giving a complete lifecycle record starting from creation.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION log_new_admission()
RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO admission_audit (admission_id, old_status, new_status, changed_at, changed_by)
    VALUES (NEW.admission_id, NULL, NEW.status, CURRENT_TIMESTAMP, CURRENT_USER);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_bed_occupancy
AFTER INSERT ON admissions
FOR EACH ROW
EXECUTE FUNCTION log_new_admission();


-- -----------------------------------------------------------------------------
-- TRIGGER 4: trg_prevent_double_booking
-- FIRES:     BEFORE INSERT on admissions
-- PURPOSE:   Raises an exception if the target bed in the target ward is
--            already occupied by an 'Admitted' patient. Prevents two patients
--            from being assigned the same physical bed.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION prevent_double_booking()
RETURNS TRIGGER
LANGUAGE plpgsql AS $$
DECLARE
    v_count INT;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM admissions
    WHERE ward_id = NEW.ward_id
      AND bed_no  = NEW.bed_no
      AND status  = 'Admitted';

    IF v_count > 0 THEN
        RAISE EXCEPTION 'Bed % in ward % is already occupied', NEW.bed_no, NEW.ward_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_prevent_double_booking
BEFORE INSERT ON admissions
FOR EACH ROW
EXECUTE FUNCTION prevent_double_booking();


-- -----------------------------------------------------------------------------
-- TRIGGER 5: trg_bills_updated_at
-- FIRES:     BEFORE UPDATE on bills
-- PURPOSE:   Automatically refreshes the updated_at timestamp on every bill
--            row modification, enabling reliable change detection downstream.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION update_modified_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_bills_updated_at
BEFORE UPDATE ON bills
FOR EACH ROW
EXECUTE FUNCTION update_modified_column();
