-- =============================================================================
-- FILE: 03_procedures.sql
-- DESCRIPTION: Stored procedures for core admission/discharge workflows
-- RUN ORDER: 3 of 7
-- =============================================================================

-- -----------------------------------------------------------------------------
-- PROCEDURE: admit_patient
-- PURPOSE:   Validates bed availability, creates admission record, and
--            decrements ward available_beds atomically.
-- USAGE:
--   CALL admit_patient(
--       p_patient_id  => 101,
--       p_doctor_id   => 'DOC0042',
--       p_ward_id     => 'W005',
--       p_bed_no      => 12,
--       p_diagnosis   => 'Malaria',
--       o_admission_id => NULL,
--       p_message      => NULL
--   );
-- -----------------------------------------------------------------------------
CREATE PROCEDURE admit_patient(
    IN  p_patient_id   INT,
    IN  p_doctor_id    VARCHAR(10),
    IN  p_ward_id      VARCHAR(10),
    IN  p_bed_no       INT,
    IN  p_diagnosis    TEXT,
    OUT o_admission_id INT,
    OUT p_message      VARCHAR(200)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_available_beds INT;
BEGIN
    SELECT available_beds INTO v_available_beds
    FROM wards
    WHERE ward_id = p_ward_id;

    IF v_available_beds IS NULL THEN
        o_admission_id := NULL;
        p_message      := 'Ward not found';

    ELSIF v_available_beds <= 0 THEN
        o_admission_id := NULL;
        p_message      := 'No beds available in the selected ward';

    ELSE
        INSERT INTO admissions (patient_id, doctor_id, ward_id, bed_no, diagnosis)
        VALUES (p_patient_id, p_doctor_id, p_ward_id, p_bed_no, p_diagnosis)
        RETURNING admission_id INTO o_admission_id;

        UPDATE wards
        SET available_beds = available_beds - 1
        WHERE ward_id = p_ward_id;

        p_message := 'Patient admitted successfully. Admission ID: ' || o_admission_id;
    END IF;
END;
$$;


-- -----------------------------------------------------------------------------
-- PROCEDURE: discharge_patient
-- PURPOSE:   Calculates total bill (daily rate × days + medication costs),
--            sets discharge date and status, and frees the bed.
-- NOTE:      Daily ward rate is currently hardcoded to ₦15,000.
--            Extend using the ward_rates table for dynamic pricing.
-- USAGE:
--   CALL discharge_patient(
--       p_admission_id => 5001,
--       p_final_bill   => NULL,
--       p_message      => NULL
--   );
-- -----------------------------------------------------------------------------
CREATE PROCEDURE discharge_patient(
    IN  p_admission_id INT,
    OUT p_final_bill   DECIMAL(10,2),
    OUT p_message      VARCHAR(200)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_ward_id   CHAR(10);
    v_med_cost  DECIMAL(12,2);
    v_base_cost DECIMAL(12,2);
    v_days      INT;
BEGIN
    SELECT ward_id, (CURRENT_DATE - admission_date)
    INTO   v_ward_id, v_days
    FROM   admissions
    WHERE  admission_id = p_admission_id
      AND  status = 'Admitted';

    IF v_ward_id IS NULL THEN
        p_message    := 'Admission not found or patient already discharged';
        p_final_bill := 0;

    ELSE
        -- Base cost: ₦15,000 per day
        v_base_cost := v_days * 15000;

        -- Medication cost: sum of (unit_cost × quantity) for this admission
        SELECT COALESCE(SUM(m.unit_cost * am.quantity), 0)
        INTO   v_med_cost
        FROM   admissions_medications am
        JOIN   medications m ON am.med_id = m.med_id
        WHERE  am.admission_id = p_admission_id;

        p_final_bill := v_base_cost + v_med_cost;

        UPDATE admissions
        SET    discharge_date = CURRENT_DATE,
               status         = 'Discharged',
               bill           = p_final_bill
        WHERE  admission_id = p_admission_id;

        UPDATE wards
        SET    available_beds = available_beds + 1
        WHERE  ward_id = v_ward_id;

        p_message := 'Discharged. Days: '   || v_days
                  || ', Meds: ₦'            || v_med_cost
                  || ', Total Bill: ₦'      || p_final_bill;
    END IF;
END;
$$;
