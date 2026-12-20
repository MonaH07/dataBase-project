/*==============================================================================
  CENG 351 - DBMS Course Project
  System:  StrokeRiskDB (Stroke Risk Screening & Cohort Analytics Database)
  DBMS:    Microsoft SQL Server (T-SQL)
  File:    02_CreateTables.sql
  Run:     Step 2 of 6 — Creates 11 3NF/BCNF tables with named PK, FK, UQ, CK,
           DEFAULT constraints, and PERSISTED computed column PulsePressure.
           Cascade actions remain strictly 1-level from Patient (Error 1785 safe).
==============================================================================*/

USE StrokeRiskDB;
GO

-- 1. dbo.Country (lookup: 25 countries)
CREATE TABLE dbo.Country (
    CountryID   TINYINT IDENTITY(1,1) NOT NULL,
    CountryName NVARCHAR(60)          NOT NULL,
    CONSTRAINT PK_Country PRIMARY KEY CLUSTERED (CountryID),
    CONSTRAINT UQ_Country_CountryName UNIQUE (CountryName)
);
GO

-- 2. dbo.WorkType (lookup: 5 employment categories)
CREATE TABLE dbo.WorkType (
    WorkTypeID   TINYINT IDENTITY(1,1) NOT NULL,
    WorkTypeName VARCHAR(30)           NOT NULL,
    CONSTRAINT PK_WorkType PRIMARY KEY CLUSTERED (WorkTypeID),
    CONSTRAINT UQ_WorkType_WorkTypeName UNIQUE (WorkTypeName)
);
GO

-- 3. dbo.RiskTier (lookup: 3 deterministic score bands)
CREATE TABLE dbo.RiskTier (
    RiskTierID TINYINT     NOT NULL,
    RiskLabel  VARCHAR(15) NOT NULL,
    MinScore   TINYINT     NOT NULL,
    MaxScore   TINYINT     NOT NULL,
    CONSTRAINT PK_RiskTier PRIMARY KEY CLUSTERED (RiskTierID),
    CONSTRAINT UQ_RiskTier_RiskLabel UNIQUE (RiskLabel),
    CONSTRAINT CK_RiskTier_Range CHECK (MinScore <= MaxScore AND MaxScore <= 100)
);
GO

-- 4. dbo.HealthRecommendation (lookup: 13 recommendations; removes transitive FD to RiskTier)
CREATE TABLE dbo.HealthRecommendation (
    RecommendationID   TINYINT IDENTITY(1,1) NOT NULL,
    RecommendationText NVARCHAR(80)          NOT NULL,
    RiskTierID         TINYINT               NOT NULL,
    CONSTRAINT PK_HealthRecommendation PRIMARY KEY CLUSTERED (RecommendationID),
    CONSTRAINT UQ_HealthRecommendation_Text UNIQUE (RecommendationText),
    CONSTRAINT FK_HealthRecommendation_RiskTier FOREIGN KEY (RiskTierID)
        REFERENCES dbo.RiskTier (RiskTierID)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

-- 5. dbo.ConditionType (lookup: 8 family-history and clinical conditions)
CREATE TABLE dbo.ConditionType (
    ConditionID       TINYINT      NOT NULL,
    ConditionCode     VARCHAR(30)  NOT NULL,
    ConditionName     NVARCHAR(60) NOT NULL,
    ConditionCategory VARCHAR(20)  NOT NULL,
    CONSTRAINT PK_ConditionType PRIMARY KEY CLUSTERED (ConditionID),
    CONSTRAINT UQ_ConditionType_Code UNIQUE (ConditionCode),
    CONSTRAINT UQ_ConditionType_Name UNIQUE (ConditionName),
    CONSTRAINT CK_ConditionType_Category CHECK (
        ConditionCategory IN ('Family History', 'Clinical Diagnosis')
    )
);
GO

-- 6. dbo.Patient (core entity: 50,000 snapshots; Age nullable on 219 source rows)
CREATE TABLE dbo.Patient (
    PatientID            INT         NOT NULL,
    Age                  TINYINT     NULL,
    Gender               VARCHAR(10) NOT NULL,
    CountryID            TINYINT     NOT NULL,
    WorkTypeID           TINYINT     NOT NULL,
    ResidenceType        VARCHAR(10) NOT NULL,
    AirPollutionExposure VARCHAR(10) NOT NULL,
    CONSTRAINT PK_Patient PRIMARY KEY CLUSTERED (PatientID),
    CONSTRAINT FK_Patient_Country FOREIGN KEY (CountryID)
        REFERENCES dbo.Country (CountryID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_Patient_WorkType FOREIGN KEY (WorkTypeID)
        REFERENCES dbo.WorkType (WorkTypeID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_Patient_PatientID CHECK (PatientID > 0),
    CONSTRAINT CK_Patient_Age CHECK (Age IS NULL OR (Age BETWEEN 18 AND 120)),
    CONSTRAINT CK_Patient_Gender CHECK (Gender IN ('Male', 'Female', 'Other')),
    CONSTRAINT CK_Patient_ResidenceType CHECK (ResidenceType IN ('Urban', 'Rural')),
    CONSTRAINT CK_Patient_AirPollution CHECK (AirPollutionExposure IN ('Low', 'Medium', 'High'))
);
GO

-- 7. dbo.ClinicalMeasurement (1:1 identifying table with Patient; keeps all 934 anomalous BP rows)
CREATE TABLE dbo.ClinicalMeasurement (
    PatientID        INT          NOT NULL,
    HeightCm         DECIMAL(5,1) NULL,
    WeightKg         DECIMAL(5,1) NULL,
    BMI              DECIMAL(4,1) NOT NULL,
    SystolicBP       SMALLINT     NOT NULL,
    DiastolicBP      SMALLINT     NOT NULL,
    PulsePressure    AS (SystolicBP - DiastolicBP) PERSISTED,
    HeartRate        SMALLINT     NOT NULL,
    BloodGlucose     DECIMAL(5,1) NULL,
    HbA1c            DECIMAL(4,1) NULL,
    TotalCholesterol DECIMAL(5,1) NULL,
    HDL              DECIMAL(4,1) NULL,
    LDL              DECIMAL(4,1) NULL,
    Triglycerides    DECIMAL(5,1) NULL,
    CONSTRAINT PK_ClinicalMeasurement PRIMARY KEY CLUSTERED (PatientID),
    CONSTRAINT FK_ClinicalMeasurement_Patient FOREIGN KEY (PatientID)
        REFERENCES dbo.Patient (PatientID)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    CONSTRAINT CK_Clinical_HeightCm CHECK (HeightCm IS NULL OR (HeightCm BETWEEN 100.0 AND 250.0)),
    CONSTRAINT CK_Clinical_WeightKg CHECK (WeightKg IS NULL OR (WeightKg BETWEEN 25.0 AND 250.0)),
    CONSTRAINT CK_Clinical_BMI CHECK (BMI BETWEEN 10.0 AND 80.0),
    CONSTRAINT CK_Clinical_SystolicBP CHECK (SystolicBP BETWEEN 60 AND 260),
    CONSTRAINT CK_Clinical_DiastolicBP CHECK (DiastolicBP BETWEEN 30 AND 180),
    CONSTRAINT CK_Clinical_HeartRate CHECK (HeartRate BETWEEN 30 AND 220),
    CONSTRAINT CK_Clinical_BloodGlucose CHECK (BloodGlucose IS NULL OR (BloodGlucose BETWEEN 40.0 AND 500.0)),
    CONSTRAINT CK_Clinical_HbA1c CHECK (HbA1c IS NULL OR (HbA1c BETWEEN 3.0 AND 20.0)),
    CONSTRAINT CK_Clinical_TotalChol CHECK (TotalCholesterol IS NULL OR (TotalCholesterol BETWEEN 80.0 AND 600.0)),
    CONSTRAINT CK_Clinical_HDL CHECK (HDL IS NULL OR (HDL BETWEEN 10.0 AND 150.0)),
    CONSTRAINT CK_Clinical_LDL CHECK (LDL IS NULL OR (LDL BETWEEN 20.0 AND 400.0)),
    CONSTRAINT CK_Clinical_Triglycerides CHECK (Triglycerides IS NULL OR (Triglycerides BETWEEN 20.0 AND 1000.0))
);
GO

-- 8. dbo.LifestyleProfile (1:1 identifying table with Patient)
CREATE TABLE dbo.LifestyleProfile (
    PatientID             INT          NOT NULL,
    SmokingStatus         VARCHAR(10)  NOT NULL,
    AlcoholConsumption    VARCHAR(15)  NOT NULL,
    PhysicalActivityLevel VARCHAR(10)  NOT NULL,
    SleepHours            DECIMAL(3,1) NULL,
    StressLevel           VARCHAR(10)  NOT NULL,
    DietQuality           VARCHAR(10)  NOT NULL,
    MedicationAdherence   VARCHAR(12)  NULL,
    ExerciseHoursPerWeek  DECIMAL(4,1) NULL,
    DailyWalkingMinutes   SMALLINT     NULL,
    CONSTRAINT PK_LifestyleProfile PRIMARY KEY CLUSTERED (PatientID),
    CONSTRAINT FK_LifestyleProfile_Patient FOREIGN KEY (PatientID)
        REFERENCES dbo.Patient (PatientID)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    CONSTRAINT CK_Lifestyle_Smoking CHECK (SmokingStatus IN ('Never', 'Former', 'Current')),
    CONSTRAINT CK_Lifestyle_Alcohol CHECK (AlcoholConsumption IN ('Never', 'Occasionally', 'Frequently')),
    CONSTRAINT CK_Lifestyle_Activity CHECK (PhysicalActivityLevel IN ('Low', 'Moderate', 'High')),
    CONSTRAINT CK_Lifestyle_SleepHours CHECK (SleepHours IS NULL OR (SleepHours BETWEEN 1.0 AND 20.0)),
    CONSTRAINT CK_Lifestyle_Stress CHECK (StressLevel IN ('Low', 'Moderate', 'High')),
    CONSTRAINT CK_Lifestyle_Diet CHECK (DietQuality IN ('Poor', 'Average', 'Healthy')),
    CONSTRAINT CK_Lifestyle_MedAdherence CHECK (
        MedicationAdherence IS NULL OR MedicationAdherence IN ('Poor', 'Average', 'Excellent')
    ),
    CONSTRAINT CK_Lifestyle_Exercise CHECK (
        ExerciseHoursPerWeek IS NULL OR (ExerciseHoursPerWeek BETWEEN 0.0 AND 40.0)
    ),
    CONSTRAINT CK_Lifestyle_Walking CHECK (
        DailyWalkingMinutes IS NULL OR (DailyWalkingMinutes BETWEEN 0 AND 600)
    )
);
GO

-- 9. dbo.RiskAssessment (1:1 with Patient via UQ_RiskAssessment_PatientID)
CREATE TABLE dbo.RiskAssessment (
    AssessmentID             INT IDENTITY(1,1) NOT NULL,
    PatientID                INT               NOT NULL,
    StrokeRiskScore          TINYINT           NOT NULL,
    RecommendationID         TINYINT           NOT NULL,
    DoctorConsultationNeeded BIT               NOT NULL,
    CONSTRAINT PK_RiskAssessment PRIMARY KEY CLUSTERED (AssessmentID),
    CONSTRAINT UQ_RiskAssessment_PatientID UNIQUE (PatientID),
    CONSTRAINT FK_RiskAssessment_Patient FOREIGN KEY (PatientID)
        REFERENCES dbo.Patient (PatientID)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    CONSTRAINT FK_RiskAssessment_Recommendation FOREIGN KEY (RecommendationID)
        REFERENCES dbo.HealthRecommendation (RecommendationID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_RiskAssessment_Score CHECK (StrokeRiskScore BETWEEN 0 AND 100)
);
GO

-- 10. dbo.PatientCondition (M:N sparse bridge storing positive 'Yes' flags)
CREATE TABLE dbo.PatientCondition (
    PatientID   INT     NOT NULL,
    ConditionID TINYINT NOT NULL,
    CONSTRAINT PK_PatientCondition PRIMARY KEY CLUSTERED (PatientID, ConditionID),
    CONSTRAINT FK_PatientCondition_Patient FOREIGN KEY (PatientID)
        REFERENCES dbo.Patient (PatientID)
        ON DELETE CASCADE ON UPDATE NO ACTION,
    CONSTRAINT FK_PatientCondition_Condition FOREIGN KEY (ConditionID)
        REFERENCES dbo.ConditionType (ConditionID)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

-- 11. dbo.RiskAssessmentAuditLog (trigger-populated history; PatientID derived via RiskAssessment for strict 3NF/BCNF)
CREATE TABLE dbo.RiskAssessmentAuditLog (
    AuditID         INT IDENTITY(1,1) NOT NULL,
    AssessmentID    INT               NOT NULL,
    OldScore        TINYINT           NULL,
    NewScore        TINYINT           NOT NULL,
    OldConsultation BIT               NULL,
    NewConsultation BIT               NOT NULL,
    ChangedAt       DATETIME2(0)      NOT NULL CONSTRAINT DF_Audit_ChangedAt DEFAULT (SYSDATETIME()),
    ChangedBy       NVARCHAR(128)     NOT NULL CONSTRAINT DF_Audit_ChangedBy DEFAULT (SUSER_SNAME()),
    CONSTRAINT PK_RiskAssessmentAuditLog PRIMARY KEY CLUSTERED (AuditID),
    CONSTRAINT FK_Audit_RiskAssessment FOREIGN KEY (AssessmentID)
        REFERENCES dbo.RiskAssessment (AssessmentID)
        ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

PRINT '=== 02_CreateTables.sql completed successfully. ===';
GO
