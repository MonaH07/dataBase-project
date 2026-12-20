\# StrokeRiskDB — Stroke Risk Screening \& Cohort Analytics Database



A normalized \*\*Microsoft SQL Server (T-SQL)\*\* relational database built for \*\*CENG 351 (Database Management Systems, Fall 2026)\*\* at Ankara Bilim University. The project transforms \*\*50,000 synthetic patient snapshots\*\* (40 attributes, 25 countries) from Kaggle into \*\*11 tables in 3NF and BCNF\*\* (`252,974` relational rows), enforcing data integrity through named constraints, triggers, views, and ACID stored procedures while supporting reproducible cohort analytics.



> \*\*Dataset \& Scope Disclaimer:\*\* Built on a synthetic cross-sectional benchmark dataset with no patient visits, follow-up dates, or clinical outcomes. This project demonstrates relational database engineering and descriptive SQL analytics only—it cannot establish medical causation or guide clinical care.



\---



\## Course Alignment (CENG 351 — DBMS)



Every layer of `StrokeRiskDB` maps directly to core topics covered in \*\*CENG 351\*\*:



| Course Topic | Applied in `StrokeRiskDB` |

| :--- | :--- |

| \*\*Database Design \& ER Modeling (Parts 1–2)\*\* | Strong entities, 1:1 identifying dependent entities (`ClinicalMeasurement`, `LifestyleProfile`), non-identifying 1:1 (`RiskAssessment`), M:N sparse bridge (`PatientCondition`), derived attribute (`PulsePressure`), and total/partial participation rules |

| \*\*Normalization (Parts 1–2)\*\* | Lossless decomposition from a 40-column flat CSV through 1NF, 2NF (partial FD removal), and \*\*3NF / BCNF\*\* (transitive FD removal across `Country`, `WorkType`, `HealthRecommendation` → `RiskTier`, and omitting `PatientID` from `RiskAssessmentAuditLog`) |

| \*\*DB Constraints \& Cascade Safety\*\* | `10` named foreign keys (1-level `ON DELETE CASCADE` from `Patient`; `NO ACTION` on lookups and audit history to avoid SQL Server Error 1785), `29` named `CHECK` constraints, `7` `UNIQUE` constraints, and `PERSISTED` computed column `PulsePressure` |

| \*\*Indexes\*\* | `7` explicit nonclustered and covering indexes (`IX\_Patient\_CountryID`, `IX\_Patient\_WorkTypeID`, `IX\_Patient\_Age`, `IX\_Clinical\_PulsePressure`, `IX\_RiskAssessment\_RecID`, `IX\_RiskAssessment\_ScoreConsult`, `IX\_PatientCondition\_ConditionID`) |

| \*\*MS SQL Views\*\* | `vw\_PatientStrokeCohort` (1 row/patient via pre-aggregated condition counts), `vw\_ConsultationQueue` (updatable queue with `WITH CHECK OPTION`), and `vw\_AnomalousBloodPressure` (`934` rows with `PulsePressure <= 0`) |

| \*\*MS SQL Triggers\*\* | `trg\_RiskAssessment\_ValidateTier` (`AFTER INSERT, UPDATE`, throwing `50001`/`50002`) and `trg\_RiskAssessment\_AuditChange` (`AFTER UPDATE` logging into `RiskAssessmentAuditLog`) |

| \*\*MS SQL Procedures \& Transactions\*\* | 4 ACID stored procedures (`TRY...CATCH`, `BEGIN/COMMIT/ROLLBACK`, `SAVE TRANSACTION`) plus a validated 50-batch ETL load (`THROW 50000`, `50003–50006`) |

| \*\*Advanced SQL Analytics\*\* | Multi-table joins, `LEFT JOIN` / `NOT EXISTS`, `UNION ALL`, nested `> AVG` subquery, CTEs, and a held-out SQL classification rule (`Q01–Q12`) |



\---



\## Schema Overview (11 Tables — 252,974 Rows)



\* \*\*Lookup tables (5):\*\* `Country` (`25`), `WorkType` (`5`), `RiskTier` (`3`), `HealthRecommendation` (`13`), `ConditionType` (`8`)

\* \*\*Core \& 1:1 tables (4):\*\* `Patient` (`50,000`), `ClinicalMeasurement` (`50,000`), `LifestyleProfile` (`50,000`), `RiskAssessment` (`50,000`)

\* \*\*Bridge \& audit tables (2):\*\* `PatientCondition` (`52,920` positive `'Yes'` links across 8 condition types; `15,867` patients have 0 rows), `RiskAssessmentAuditLog` (trigger-populated)



\*\*Data preservation:\*\*

\* \*\*12,060 incomplete rows (`24.12%`)\*\* are kept explicitly as SQL `NULL` across 13 nullable columns—dropping them would discard \*\*2,919 of 12,112 High-risk records (`24.10%`)\*\*.

\* \*\*934 inverted or equal blood pressure readings\*\* (`SystolicBP <= DiastolicBP`) are preserved and flagged through `PulsePressure` and `vw\_AnomalousBloodPressure`.



\---



\## Key Cohort Findings



\* \*\*Risk tier split (`50,000` snapshots):\*\* Low (`0–34`): `3,513` (`7.03%`) | Moderate (`35–64`): `34,375` (`68.75%`) | High (`65–100`): `12,112` (`24.22%`) | Avg. score: `54.78`

\* \*\*Consultation queue (`vw\_ConsultationQueue`):\*\* `36,579` patients (`349` Low, `24,118` Moderate, `12,112` High)

\* \*\*Top condition high-risk rates (`Q04`):\*\* Previous TIA `61.87%` (`1,535/2,481`, avg. `69.04`), Atrial Fibrillation `50.20%` (`1,500/2,988`, avg. `64.48`)

\* \*\*Escalation by condition count (`Q05`):\*\* 0 → `10.52%`, 1 → `22.15%`, 2 → `37.01%`, 3 → `53.63%`, 4 → `73.31%`, 5 → `81.25%`, 6 → `50.00%` (n=2)

\* \*\*Lifestyle \& environmental factors (`Q07`):\*\* Current smokers `30.00%` vs. never-smokers `17.38%`; poor medication adherence `32.35%` vs. excellent `20.46%` (`1,051` `NULL` rows at `23.41%`); high air pollution `28.19%` vs. low `22.34%`; urban `26.36%` vs. rural `22.08%`

\* \*\*Held-out SQL risk rule (`Q11`, `PatientID % 5 = 0` split):\*\* Trained on `40,000` rows (`24.30%` High-risk base rate) by age decade and capped condition count (`0–4+`), evaluated on `10,000` test rows: `TP = 1,676`, `FN = 714`, `FP = 2,202`, `TN = 5,408` (Recall `70.13%`, Precision `43.22%`, Accuracy `70.84%` vs. `76.10%` majority baseline)



\---



\## Execution Order (MS SQL Server 2025 / SSMS 22)



Run the scripts in exact numeric order (`F5` in SSMS):



1\. `01\_CreateDatabase.sql` — non-destructive database creation (optional `DROP DATABASE` block is commented out)

2\. `02\_CreateTables.sql` — creates 11 tables in 3NF/BCNF with named PK, FK, UQ, CK constraints and `PERSISTED` `PulsePressure`

3\. `03\_CreateIndexes.sql` — creates 7 nonclustered and covering indexes

4\. `04\_InsertData.sql` — loads all 50,000 rows via `#RawStroke` in `50 × 1,000` batches and validates counts, tiers, and 1:1 completeness before committing \*(run before `05\_BusinessRules.sql` for load speed)\*

5\. `05\_BusinessRules.sql` — creates 3 views, 2 `AFTER` triggers, and 4 ACID stored procedures

6\. `06\_TestQueries.sql` — runs analytical cohort queries (`Q01–Q12`, Section D) alongside structural and rollback verification checks



\---



\## Dataset Citation



\* \*\*Title:\*\* Stroke Risk Prediction Dataset (`stroke\_risk\_prediction\_dataset.csv`)

\* \*\*Author:\*\* Mobeen Fatima (`mobeenfatimah`)

\* \*\*Source:\*\* \[Kaggle](https://www.kaggle.com/datasets/mobeenfatimah/stroke-risk-prediction-dataset) (accessed December 20, 2026)

