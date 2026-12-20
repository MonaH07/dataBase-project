# 🧠 StrokeRiskDB — Stroke Risk Screening & Cohort Analytics

A normalized **Microsoft SQL Server (T-SQL)** relational database developed for **CENG 351 — Database Management Systems (Fall 2026)** at Ankara Bilim University.

The project transforms **50,000 synthetic patient records** across 25 countries into 11 normalized tables, supporting data integrity, transaction management, and SQL-based cohort analytics.

## 🚀 Key Features

- Database normalization up to **3NF and BCNF**
- 11 relational tables containing 252,974 rows
- Primary keys, foreign keys, and integrity constraints
- 7 indexes, 3 views, 2 triggers, and 4 stored procedures
- ACID transactions and automated audit logging
- 12 analytical SQL queries and a rule-based classification experiment

## 📊 Key Findings

| Risk Tier | Patients | Percentage |
|---|---:|---:|
| 🟢 Low | 3,513 | 7.03% |
| 🟡 Moderate | 34,375 | 68.75% |
| 🔴 High | 12,112 | 24.22% |
| **Total** | **50,000** | **100%** |

- **Average risk score:** 54.78
- **Consultation queue:** 36,579 patients
- **Blood pressure anomalies:** 934 records
- **SQL classification accuracy:** 70.84%

## 🛠️ Technologies

- Microsoft SQL Server 2025
- SQL Server Management Studio (SSMS) 22
- T-SQL

## ▶️ How to Run

Execute the following scripts in order using SSMS:

| Order | Script | Purpose |
|---|---|---|
| 01 | `01_CreateDatabase.sql` | Create database |
| 02 | `02_CreateTables.sql` | Define tables and constraints |
| 03 | `03_CreateIndexes.sql` | Create indexes |
| 04 | `04_InsertData.sql` | Load and validate data |
| 05 | `05_BusinessRules.sql` | Create views, triggers, and procedures |
| 06 | `06_TestQueries.sql` | Run tests and analytics |

## 📁 Dataset

[Stroke Risk Prediction Dataset — Kaggle](https://www.kaggle.com/datasets/mobeenfatimah/stroke-risk-prediction-dataset)

> **Disclaimer:** This project uses synthetic data for academic purposes only and is unsuitable for clinical decision-making.
