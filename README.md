# 🧠 StrokeRiskDB — Stroke Risk Screening & Cohort Analytics Database

![SQL Server](https://img.shields.io/badge/Microsoft_SQL_Server-2025-CC2927?style=for-the-badge&logo=microsoftsqlserver&logoColor=white)
![T-SQL](https://img.shields.io/badge/T--SQL-Database-0078D4?style=for-the-badge)
![Normalization](https://img.shields.io/badge/Normalization-3NF%20%7C%20BCNF-success?style=for-the-badge)
![Dataset](https://img.shields.io/badge/Patients-50%2C000-orange?style=for-the-badge)

A normalized relational database developed using **Microsoft SQL Server (T-SQL)** for **CENG 351 — Database Management Systems (Fall 2026)** at Ankara Bilim University.

StrokeRiskDB transforms 50,000 synthetic patient records from Kaggle into a normalized relational database consisting of 11 tables in Third Normal Form (3NF) and Boyce-Codd Normal Form (BCNF).

The project demonstrates database design, normalization, data integrity, transaction management, indexing, and advanced SQL analytics.

> [!IMPORTANT]
> This project uses a synthetic, cross-sectional dataset without patient visits, follow-up dates, or observed clinical outcomes. It is intended for educational purposes and descriptive SQL analytics only. It cannot establish medical causation or guide clinical care.

---

## 📑 Table of Contents

- [Project Overview](#project-overview)
- [Technologies](#technologies)
- [Key Features](#key-features)
- [Database Schema](#database-schema)
- [Database Objects](#database-objects)
- [Data Quality](#data-quality)
- [Cohort Analytics](#cohort-analytics)
- [SQL Classification Rule](#sql-classification-rule)
- [Installation and Execution](#installation-and-execution)
- [Course Alignment](#course-alignment)
- [Dataset](#dataset)

---

## Project Overview

| Metric | Value |
|---|---:|
| Patient Records | 50,000 |
| Original Attributes | 40 |
| Countries | 25 |
| Normalized Tables | 11 |
| Total Relational Rows | 252,974 |
| Foreign Keys | 10 |
| CHECK Constraints | 29 |
| UNIQUE Constraints | 7 |
| Explicit Indexes | 7 |
| Views | 3 |
| Triggers | 2 |
| Stored Procedures | 4 |
| Analytical Queries | 12 |

---

## Technologies

| Technology | Purpose |
|---|---|
| Microsoft SQL Server 2025 | Relational database management |
| SQL Server Management Studio 22 | Database development and testing |
| T-SQL | Database programming and analytics |
| Kaggle | Synthetic dataset source |
| 3NF / BCNF | Relational database normalization |

---

## Key Features

- Relational database design using ER modeling.
- Database normalization up to 3NF and BCNF.
- Primary, foreign, unique, and check constraints.
- One-to-one and many-to-many relationships.
- Nonclustered and covering indexes.
- Persistent computed columns.
- Automated business rule validation through triggers.
- Risk assessment audit logging.
- ACID-compliant stored procedures.
- Transaction management and rollback handling.
- Batch-based ETL with data validation.
- Advanced SQL cohort analytics.
- Held-out classification evaluation using SQL.

---

## Database Schema

The database consists of **11 normalized tables** organized into three logical groups.

### Lookup Tables

| Table | Rows | Description |
|---|---:|---|
| `Country` | 25 | Country reference data |
| `WorkType` | 5 | Employment categories |
| `RiskTier` | 3 | Stroke risk classifications |
| `HealthRecommendation` | 13 | Recommendations associated with risk tiers |
| `ConditionType` | 8 | Medical condition categories |

### Core Tables

| Table | Rows | Description |
|---|---:|---|
| `Patient` | 50,000 | Patient demographic information |
| `ClinicalMeasurement` | 50,000 | Clinical and physiological measurements |
| `LifestyleProfile` | 50,000 | Lifestyle and environmental factors |
| `RiskAssessment` | 50,000 | Risk scores and recommendations |

### Bridge and Audit Tables

| Table | Rows | Description |
|---|---:|---|
| `PatientCondition` | 52,920 | Many-to-many patient-condition relationships |
| `RiskAssessmentAuditLog` | Dynamic | Trigger-generated risk assessment history |

### Relationship Design

- **One-to-One (1:1)** — `Patient` and `ClinicalMeasurement`
- **One-to-One (1:1)** — `Patient` and `LifestyleProfile`
- **One-to-One (1:1)** — `Patient` and `RiskAssessment`
- **Many-to-Many (M:N)** — `Patient` and `ConditionType` through `PatientCondition`

The `PatientCondition` bridge stores only positive condition records. A total of **15,867 patients** have no recorded positive conditions.

### Computed Column

Pulse pressure is implemented as a persisted computed column.

```sql
PulsePressure AS (SystolicBP - DiastolicBP) PERSISTED
```

---

## Database Objects

### Constraints

| Constraint Type | Count |
|---|---:|
| Foreign Key | 10 |
| CHECK | 29 |
| UNIQUE | 7 |

The database implements controlled cascading deletes and `NO ACTION` policies to preserve referential integrity and prevent multiple cascade paths in SQL Server.

### Indexes

Seven explicit nonclustered and covering indexes support query performance.

- `IX_Patient_CountryID`
- `IX_Patient_WorkTypeID`
- `IX_Patient_Age`
- `IX_Clinical_PulsePressure`
- `IX_RiskAssessment_RecID`
- `IX_RiskAssessment_ScoreConsult`
- `IX_PatientCondition_ConditionID`

### Views

| View | Purpose |
|---|---|
| `vw_PatientStrokeCohort` | Consolidates patient information into one row per patient |
| `vw_ConsultationQueue` | Provides an updatable consultation queue using `WITH CHECK OPTION` |
| `vw_AnomalousBloodPressure` | Identifies invalid or unusual blood pressure relationships |

### Triggers

| Trigger | Event | Purpose |
|---|---|---|
| `trg_RiskAssessment_ValidateTier` | AFTER INSERT, UPDATE | Validates risk scores against risk tiers |
| `trg_RiskAssessment_AuditChange` | AFTER UPDATE | Records assessment changes in the audit log |

### Stored Procedures

Four transactional stored procedures demonstrate ACID principles through:

- `BEGIN TRANSACTION`
- `COMMIT TRANSACTION`
- `ROLLBACK TRANSACTION`
- `SAVE TRANSACTION`
- `TRY...CATCH`
- `THROW`

---

## Data Quality

### Missing Values

The database preserves incomplete records using SQL `NULL` values across 13 nullable columns.

| Metric | Value |
|---|---:|
| Incomplete Records | 12,060 |
| Percentage of Dataset | 24.12% |
| High-Risk Records Affected | 2,919 |
| Percentage of High-Risk Records Affected | 24.10% |

Removing incomplete records would eliminate nearly one-quarter of all high-risk observations.

### Blood Pressure Anomalies

A total of **934 records** contain inverted or equal blood pressure readings.

```sql
SystolicBP <= DiastolicBP
```

These records are preserved and flagged through the computed `PulsePressure` column and the `vw_AnomalousBloodPressure` view.

---

## Cohort Analytics

The project includes 12 analytical SQL queries (`Q01–Q12`) covering risk distribution, medical conditions, lifestyle factors, demographic characteristics, and data quality.

### Risk Tier Distribution

| Risk Tier | Score Range | Patients | Percentage |
|---|---:|---:|---:|
| 🟢 Low | 0–34 | 3,513 | 7.03% |
| 🟡 Moderate | 35–64 | 34,375 | 68.75% |
| 🔴 High | 65–100 | 12,112 | 24.22% |
| **Total** | **0–100** | **50,000** | **100%** |

**Average Risk Score:** 54.78

```mermaid
pie showData
    title Stroke Risk Tier Distribution
    "Low" : 3513
    "Moderate" : 34375
    "High" : 12112
```

### Consultation Queue

A total of **36,579 patients** appear in the consultation queue.

| Risk Tier | Patients |
|---|---:|
| Low | 349 |
| Moderate | 24,118 |
| High | 12,112 |
| **Total** | **36,579** |

### Medical Conditions and High-Risk Classification

| Medical Condition | High-Risk Patients | High-Risk Rate | Average Score |
|---|---:|---:|---:|
| Previous TIA | 1,535 / 2,481 | 61.87% | 69.04 |
| Atrial Fibrillation | 1,500 / 2,988 | 50.20% | 64.48 |

### High-Risk Rate by Condition Count

| Number of Conditions | High-Risk Rate |
|---:|---:|
| 0 | 10.52% |
| 1 | 22.15% |
| 2 | 37.01% |
| 3 | 53.63% |
| 4 | 73.31% |
| 5 | 81.25% |
| 6 | 50.00% |

> The six-condition group contains only two patients, limiting the interpretation of its percentage.

### Lifestyle and Environmental Factors

| Factor | Category | High-Risk Rate |
|---|---|---:|
| Smoking | Current smoker | 30.00% |
| Smoking | Never smoked | 17.38% |
| Medication Adherence | Poor | 32.35% |
| Medication Adherence | Excellent | 20.46% |
| Medication Adherence | Missing | 23.41% |
| Air Pollution | High | 28.19% |
| Air Pollution | Low | 22.34% |
| Residence | Urban | 26.36% |
| Residence | Rural | 22.08% |

These findings describe associations within the synthetic dataset. High-risk rates represent the proportion of records assigned to the High risk tier.

---

## SQL Classification Rule

Query `Q11` implements a classification rule entirely in SQL using age groups and medical condition counts.

### Dataset Split

| Dataset | Records | Percentage |
|---|---:|---:|
| Training | 40,000 | 80% |
| Testing | 10,000 | 20% |

A deterministic split ensures reproducible evaluation.

```sql
-- Testing dataset
WHERE PatientID % 5 = 0

-- Training dataset
WHERE PatientID % 5 <> 0
```

The classification rule groups patients by age decade and condition count, capped at four or more conditions.

### Confusion Matrix

| Actual / Predicted | High Risk | Non-High Risk |
|---|---:|---:|
| **High Risk** | 1,676 (TP) | 714 (FN) |
| **Non-High Risk** | 2,202 (FP) | 5,408 (TN) |

### Performance Metrics

| Metric | Result |
|---|---:|
| Recall | 70.13% |
| Precision | 43.22% |
| Accuracy | 70.84% |
| Majority-Class Baseline | 76.10% |

The classification rule identified 70.13% of high-risk records in the test dataset. Its overall accuracy was 5.26 percentage points below the majority-class baseline.

The experiment demonstrates reproducible SQL-based classification and evaluation using synthetic risk labels.

---

## Installation and Execution

### Prerequisites

- Microsoft SQL Server 2025
- SQL Server Management Studio (SSMS) 22

### Execution Order

Open the SQL scripts in SSMS and execute them in the following order using `F5`.

| Order | Script | Description |
|---:|---|---|
| 01 | `01_CreateDatabase.sql` | Creates the database |
| 02 | `02_CreateTables.sql` | Creates normalized tables and constraints |
| 03 | `03_CreateIndexes.sql` | Creates seven performance indexes |
| 04 | `04_InsertData.sql` | Loads and validates the dataset |
| 05 | `05_BusinessRules.sql` | Creates views, triggers, and stored procedures |
| 06 | `06_TestQueries.sql` | Executes analytical queries and verification tests |

> [!NOTE]
> Execute `04_InsertData.sql` before `05_BusinessRules.sql` to improve initial data-loading performance.

### ETL Process

The data-loading script uses a temporary staging table named `#RawStroke`.

- 50 batches of 1,000 records each.
- 50,000 source records.
- Risk tier consistency validation.
- Row count verification.
- One-to-one relationship completeness checks.
- Transaction rollback on validation failure.

### Verification

After executing all scripts, run the following queries to inspect the database.

```sql
USE StrokeRiskDB;
GO

-- Verify patient count
SELECT COUNT(*) AS TotalPatients
FROM Patient;

-- Preview the patient cohort
SELECT TOP (10) *
FROM vw_PatientStrokeCohort;

-- Verify consultation queue size
SELECT COUNT(*) AS ConsultationQueueSize
FROM vw_ConsultationQueue;

-- Verify blood pressure anomalies
SELECT COUNT(*) AS AnomalousReadings
FROM vw_AnomalousBloodPressure;
```

Expected results after the initial data load:

| Verification | Expected Result |
|---|---:|
| Total Patients | 50,000 |
| Consultation Queue | 36,579 |
| Anomalous Readings | 934 |

---

## Course Alignment

This project was developed as part of **CENG 351 — Database Management Systems** at Ankara Bilim University.

| Course Topic | Project Implementation |
|---|---|
| ER Modeling | Strong entities, dependent entities, cardinality, and participation constraints |
| Relational Design | One-to-one and many-to-many relationships |
| Normalization | 1NF, 2NF, 3NF, and BCNF |
| Functional Dependencies | Removal of partial and transitive dependencies |
| Integrity Constraints | Primary keys, foreign keys, UNIQUE, and CHECK constraints |
| Referential Integrity | Controlled cascading deletes and NO ACTION policies |
| Indexing | Nonclustered and covering indexes |
| Views | Analytical, diagnostic, and updatable views |
| Triggers | Business rule validation and audit logging |
| Stored Procedures | Transactional database operations |
| Transaction Management | ACID, rollback, savepoints, and error handling |
| Advanced SQL | Joins, subqueries, CTEs, aggregation, and set operations |
| Data Analytics | Cohort analysis and SQL-based classification |

---

## Dataset

**Dataset:** Stroke Risk Prediction Dataset

**File:** `stroke_risk_prediction_dataset.csv`

**Source:** [Kaggle — Stroke Risk Prediction Dataset](https://www.kaggle.com/datasets/mobeenfatimah/stroke-risk-prediction-dataset)

**Accessed:** December 20, 2026

| Property | Value |
|---|---|
| Dataset Type | Synthetic |
| Records | 50,000 |
| Attributes | 40 |
| Countries | 25 |
| Data Format | CSV |

---

## Academic Information

| | |
|---|---|
| **University** | Ankara Bilim University |
| **Course Code** | CENG 351 |
| **Course Name** | Database Management Systems |
| **Semester** | Fall 2026 |
| **Project** | StrokeRiskDB |
| **Database Platform** | Microsoft SQL Server |

---

## Disclaimer

This repository is an academic database engineering project developed for educational and research demonstration purposes.

All analytical findings are derived from synthetic data. The database and its classification rules are unsuitable for clinical diagnosis, treatment recommendations, or real-world medical decision-making.
