/*==============================================================================
  CENG 351 - DBMS Course Project
  System:  StrokeRiskDB (Stroke Risk Screening & Cohort Analytics Database)
  DBMS:    Microsoft SQL Server (T-SQL)
  File:    03_CreateIndexes.sql
  Run:     Step 3 of 6 — Creates 7 nonclustered and covering indexes for
           foreign keys, age-band scans, anomalous BP audits, and risk queues.
==============================================================================*/

USE StrokeRiskDB;
GO

CREATE NONCLUSTERED INDEX IX_Patient_CountryID
    ON dbo.Patient (CountryID)
    INCLUDE (ResidenceType, AirPollutionExposure);
GO

CREATE NONCLUSTERED INDEX IX_Patient_WorkTypeID
    ON dbo.Patient (WorkTypeID);
GO

CREATE NONCLUSTERED INDEX IX_Patient_Age
    ON dbo.Patient (Age)
    INCLUDE (Gender, CountryID, ResidenceType);
GO

CREATE NONCLUSTERED INDEX IX_Clinical_PulsePressure
    ON dbo.ClinicalMeasurement (PulsePressure)
    INCLUDE (SystolicBP, DiastolicBP, BMI);
GO

CREATE NONCLUSTERED INDEX IX_RiskAssessment_RecID
    ON dbo.RiskAssessment (RecommendationID)
    INCLUDE (PatientID, StrokeRiskScore, DoctorConsultationNeeded);
GO

CREATE NONCLUSTERED INDEX IX_RiskAssessment_ScoreConsult
    ON dbo.RiskAssessment (StrokeRiskScore, DoctorConsultationNeeded)
    INCLUDE (PatientID, RecommendationID);
GO

CREATE NONCLUSTERED INDEX IX_PatientCondition_ConditionID
    ON dbo.PatientCondition (ConditionID, PatientID);
GO

PRINT '=== 03_CreateIndexes.sql completed successfully. ===';
GO
