 🏥 Hospital Management System — PostgreSQL Database

A production-ready relational database schema for managing hospital operations — from patient admissions and ward allocation to billing, prescriptions, and department-level analytics.

Built in **PostgreSQL**, fully normalized to **3NF**, with stored procedures, triggers, role-based access control, row-level security, and 13 reporting views.

---

## 📌 The Problem It Solves

Hospitals manage enormous volumes of operational data every day — patient records, bed assignments, doctor schedules, drug prescriptions, and payments. Without a structured database:

- Beds get **double-booked**, leading to patient safety incidents
- Bills are raised **without medications factored in**, causing revenue leakage
- Staff access **sensitive records they shouldn't see**, violating data privacy laws (e.g. NDPR, HIPAA)
- Management has **no visibility** into ward occupancy, readmission rates, or department performance
- Discharge decisions happen **without billing being completed**, creating payment gaps

This system closes those gaps with a carefully designed schema, automated business logic, and tiered access control.

## 📌  Solution Overview

This project builds a fully normalized (3NF) Hospital Management System database using PostgreSQL that:

✔ Centralizes hospital operations
- Patients
- Doctors
- Admissions
- Wards
- Medications
- Billing & Payments

✔ Automates core workflows
- Patient admission with bed availability checks
- Automated discharge + bill generation
- Payment tracking and reconciliation

✔ Enforces business rules using triggers
- Prevents double-bed booking
- Blocks discharge without billing
- Auto-updates audit logs 

✔ Implements hospital security model
- Role-based access (Doctor, Nurse, Billing, Analyst, DBA)
- Row-Level Security (Doctors see only their patients)
- Data anonymization for analytics

✔ Provides real-time analytics
- Bed occupancy rates
- Department performance
- Doctor efficiency
- Revenue tracking
- Patient readmission risk
- Medication usage trends

---
## ✨ Key Features

| Feature | Description |
|---|---|
| **3NF Schema** | 9 core tables, no data redundancy, clean foreign key relationships |
| **Stored Procedures** | `admit_patient` and `discharge_patient` handle full admission/discharge workflows atomically |
| **5 Triggers** | Prevent double-booking, block billing-less discharges, auto-audit status changes |
| **Role-Based Access** | 5 roles (Nurse, Doctor, Billing, Analyst, DBA) with least-privilege permissions |
| **Row-Level Security** | Doctors can only query their own patients' admissions |
| **13 Reporting Views** | Bed occupancy, revenue by ward/dept, readmission risk, doctor performance, and more |
| **Audit Trail** | Every admission status change is logged automatically to `admission_audit` |
| **Anonymised Views** | Analysts access patient data without seeing PII |
| **Sample Data** | Scripts to seed up to 1M patients, 100K admissions, and 150K prescription records |

---

## 🗂️ Repository Structure

```
hospital-db/
├── README.md
├── sql/
│   ├── schema/
│   │   └── 01_tables.sql          # All table definitions (CREATE TABLE)
│   ├── indexes/
│   │   └── 02_indexes.sql         # Performance indexes
│   ├── procedures/
│   │   └── 03_procedures.sql      # admit_patient, discharge_patient
│   ├── triggers/
│   │   └── 04_triggers.sql        # All 5 triggers + audit table
│   ├── views/
│   │   └── 05_views.sql           # 13 reporting views
│   ├── roles/
│   │   └── 06_roles_permissions.sql  # Users, roles, grants, RLS
│   └── data/
│       └── 07_sample_data.sql     # Seed data generators
├── docs/
│   ├── erd.md                     # Entity Relationship Description
│   └── roles.md                   # Roles & permissions matrix
└── .gitignore
```

---

## 🧱 Schema Overview

```
departments ──< doctors ──< admissions >── patients
                               │
                    ┌──────────┼──────────┐
                  wards   medications   payments
                         (via adm_meds)    │
                                         bills
```

### Core Tables

| Table | Description |
|---|---|
| `departments` | Hospital departments (Cardiology, Pediatrics, etc.) |
| `doctors` | Doctors with department assignments and license numbers |
| `patients` | Patient records including blood type and DOB |
| `wards` | Ward inventory tracking total and available beds |
| `medications` | Drug catalogue with unit costs |
| `admissions` | Central fact table: links patient, doctor, ward, diagnosis, billing |
| `admissions_medications` | Junction table for prescribed medications per admission |
| `payments` | Payment transactions against an admission |
| `bills` | Final bill per admission with payment status tracking |

---

## ⚙️ Stored Procedures

### `admit_patient`
Safely admits a patient by:
1. Checking bed availability in the target ward
2. Creating the admission record
3. Decrementing `available_beds` atomically

```sql
CALL admit_patient(
    p_patient_id  => 101,
    p_doctor_id   => 'DOC0042',
    p_ward_id     => 'W005',
    p_bed_no      => 12,
    p_diagnosis   => 'Malaria',
    o_admission_id => NULL,   -- OUT
    p_message      => NULL    -- OUT
);
```

### `discharge_patient`
Discharges a patient by:
1. Calculating the bill (daily ward rate × days + medication costs)
2. Updating admission status and discharge date
3. Freeing the bed back to the ward

```sql
CALL discharge_patient(
    p_admission_id => 5001,
    p_final_bill   => NULL,  -- OUT
    p_message      => NULL   -- OUT
);
```

---

## 🔁 Triggers

| Trigger | Table | Event | Purpose |
|---|---|---|---|
| `trg_check_discharge` | `admissions` | BEFORE UPDATE | Blocks discharge if bill = 0 |
| `trg_admission_audit` | `admissions` | AFTER UPDATE | Logs every status change |
| `trg_bed_occupancy` | `admissions` | AFTER INSERT | Logs new admissions to audit |
| `trg_prevent_double_booking` | `admissions` | BEFORE INSERT | Blocks duplicate bed assignment |
| `trg_bills_updated_at` | `bills` | BEFORE UPDATE | Auto-stamps `updated_at` |

---

## 📊 Reporting Views

| View | Description |
|---|---|
| `v_daily_bed_occupancy` | Per-ward bed utilisation and occupancy rate |
| `v_monthly_admissions` | Admissions and discharges grouped by ward and month |
| `v_top_medications` | Most frequently prescribed drugs |
| `v_avg_length_of_stay` | Average days admitted per diagnosis |
| `v_revenue_by_department` | Total revenue attributed to each department |
| `v_patient_demographics` | Patient count by birth year and blood type |
| `v_daily_medication_usage` | Today's prescription volumes |
| `v_monthly_revenue` | Monthly revenue, payments, and outstanding balances |
| `v_doctor_performance` | Per-doctor patient count, avg bill, avg stay length |
| `v_department_kpis` | Aggregated KPIs per department |
| `v_longest_stays` | Top 10 longest admitted patients |
| `v_revenue_by_ward` | Total revenue earned per ward |
| `v_readmission_flags` | High/Medium/Low readmission risk scoring per patient |
| `v_patients_summary` | Full patient profile with admission history |
| `v_patients_anonymous` | PII-free patient view for analysts |

---

## 🔐 Access Control

Five roles follow the **principle of least privilege**:

| Role | Can Do |
|---|---|
| `role_nurse` | View patients, wards, doctors; update admissions; prescribe medications |
| `role_doctor` | Update patients; manage admissions and prescriptions (own records only via RLS) |
| `role_billing` | View limited patient info; manage payments and bills |
| `role_analyst` | Read-only across admissions, payments, medications; access anonymised patient view |
| `role_dba` | Full schema control, `CREATEDB`, `CREATEROLE` |

**Row-Level Security** on the `admissions` table ensures doctors only see and update records where `doctor_id = current_setting('app.user_id')`.

---

## 🚀 Getting Started

### Prerequisites
- PostgreSQL 13 or later
- `psql` CLI or a GUI client (pgAdmin, DBeaver, TablePlus)

### Installation

```bash
# Clone the repository
git clone https://github.com/your-username/hospital-db.git
cd hospital-db

# Connect to your PostgreSQL instance and run scripts in order
psql -U postgres -d your_database -f sql/schema/01_tables.sql
psql -U postgres -d your_database -f sql/indexes/02_indexes.sql
psql -U postgres -d your_database -f sql/procedures/03_procedures.sql
psql -U postgres -d your_database -f sql/triggers/04_triggers.sql
psql -U postgres -d your_database -f sql/views/05_views.sql
psql -U postgres -d your_database -f sql/roles/06_roles_permissions.sql

# Optional: seed with sample data
psql -U postgres -d your_database -f sql/data/07_sample_data.sql
```

> ⚠️ The sample data script generates up to **1,000,000 patients** and **100,000 admissions**. For a lighter test environment, reduce the `scale` values inside `07_sample_data.sql` before running.

---

## 💡 Example Queries

```sql
-- Doctors ranked by patient volume
SELECT *, RANK() OVER (ORDER BY total_patients DESC) AS patient_rank
FROM v_doctor_performance;

-- Wards with high occupancy
SELECT * FROM v_daily_bed_occupancy WHERE occupancy_rate > 80;

-- Patients at high readmission risk
SELECT * FROM v_readmission_flags WHERE readmission_risk = 'High Risk';

-- Revenue summary for a specific month
SELECT * FROM v_monthly_revenue WHERE year = 2024 AND month = 6;

-- Oldest patients with O+ blood type
SELECT * FROM v_patients_summary WHERE birth_year < 1960 AND blood_type = 'O+';
```

## 🗺️ Potential Extensions

- [ ] **Appointment scheduling** — outpatient queue management
- [ ] **Staff shifts** — nurse/doctor rota linked to wards
- [ ] **Lab results** — test requests and result tracking per admission
- [ ] **Insurance claims** — claim lifecycle from submission to settlement
- [ ] **REST API layer** — expose endpoints via PostgREST or a Node.js/Python backend
- [ ] **BI dashboard** — connect Metabase, Grafana, or Power BI to the reporting views

---
## 👤 Author
Muizz Adio Adeniyi

