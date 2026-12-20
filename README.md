# StrokeRiskDB — Stroke Risk Screening & Cohort Analytics

A normalized **Microsoft SQL Server (T-SQL)** relational database developed for **CENG 351 — Database Management Systems (Fall 2026)** at Ankara Bilim University.

The project transforms **50,000 synthetic patient records** across 25 countries into 11 normalized tables (`252,974` total rows), supporting data integrity, transaction management, and SQL-based cohort analytics.

## Key Features

- Database normalization up to **3NF and BCNF** (11 tables, `252,974` rows)
- Named PK, FK, `UNIQUE`, and `CHECK` constraints with Error 1785-safe cascade rules
- `PERSISTED` computed column (`PulsePressure`) for fast anomaly filtering
- 7 nonclustered/covering indexes, 3 views (`WITH CHECK OPTION`), 2 triggers, and 4 stored procedures
- ACID transactions with `TRY...CATCH` rollback handling and automated audit logging
- 12 analytical SQL queries (`Q01–Q12`), including a held-out rule-based classification experiment

## Key Findings

| Risk Tier | Patients | Percentage |
|---|---:|---:|
| 🟢 Low | 3,513 | 7.03% |
| 🟡 Moderate | 34,375 | 68.75% |
| 🔴 High | 12,112 | 24.22% |
| **Total** | **50,000** | **100%** |

- **Average risk score:** 54.78
- **Consultation queue:** 36,579 patients (`100%` of High-risk records included)
- **Preserved missing data:** 12,060 incomplete rows retained as SQL `NULL` (avoiding the loss of 2,919 High-risk records)
- **Blood pressure anomalies:** 934 inverted/equal readings flagged via `vw_AnomalousBloodPressure`
- **Held-out SQL rule (`Q11`, 10,000 test rows):** Recall **70.13%**, Precision **43.22%**, Accuracy **70.84%** (vs. 76.10% majority-class baseline)

## Technologies

- Microsoft SQL Server 2025
- SQL Server Management Studio (SSMS) 22
- T-SQL

## How to Run

Execute the scripts in strict numeric order using SSMS (`F5`). Run `04_InsertData.sql` before `05_BusinessRules.sql` so the bulk load validates before triggers activate.

| Order | Script | Purpose |
|---|---|---|
| 01 | `01_CreateDatabase.sql` | Create database (non-destructive by default) |
| 02 | `02_CreateTables.sql` | Define 11 tables, constraints, and `PulsePressure` |
| 03 | `03_CreateIndexes.sql` | Create 7 nonclustered and covering indexes |
| 04 | `04_InsertData.sql` | Load and validate 50,000 source records |
| 05 | `05_BusinessRules.sql` | Create views, triggers, and ACID procedures |
| 06 | `06_TestQueries.sql` | Run structural/rule checks and analytics (`Q01–Q12`) |

## Dataset

[Stroke Risk Prediction Dataset — Kaggle](https://www.kaggle.com/datasets/mobeenfatimah/stroke-risk-prediction-dataset)

> **Disclaimer:** This project uses synthetic data for academic purposes only and is unsuitable for clinical decision-making.
