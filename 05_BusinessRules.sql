/*==============================================================================
  CENG 351 - DBMS Course Project
  System:  StrokeRiskDB (Stroke Risk Screening & Cohort Analytics Database)
  DBMS:    Microsoft SQL Server (T-SQL)
  File:    05_BusinessRules.sql
  Run:     Step 5 of 6 — Creates 3 Views (1 with WITH CHECK OPTION),
           2 AFTER Triggers, and 4 Stored Procedures (ACID TRY...CATCH).
           Each CREATE OR ALTER starts its own GO batch.
==============================================================================*/

USE StrokeRiskDB;
GO

-- VIEW 1: Unified analytical cohort view (1 row per patient, no duplication)
CREATE OR ALTER VIEW dbo.vw_PatientStrokeCohort
AS
SELECT
    p.PatientID,
    p.Age,
    p.Gender,
    c.CountryName,
    wt.WorkTypeName,
    p.ResidenceType,
    p.AirPollutionExposure,
    cm.HeightCm,
    cm.WeightKg,
    cm.BMI,
    cm.SystolicBP,
    cm.DiastolicBP,
    cm.PulsePressure,
    cm.HeartRate,
    cm.BloodGlucose,
    cm.HbA1c,
    cm.TotalCholesterol,
    cm.HDL,
    cm.LDL,
    cm.Triglycerides,
    lp.SmokingStatus,
    lp.AlcoholConsumption,
    lp.PhysicalActivityLevel,
    lp.SleepHours,
    lp.StressLevel,
    lp.DietQuality,
    lp.MedicationAdherence,
    lp.ExerciseHoursPerWeek,
    lp.DailyWalkingMinutes,
    ISNULL(cc.ConditionCount, 0) AS ConditionCount,
    ra.AssessmentID,
    ra.StrokeRiskScore,
    rt.RiskTierID,
    rt.RiskLabel,
    hr.RecommendationText,
    ra.DoctorConsultationNeeded
FROM dbo.Patient AS p
INNER JOIN dbo.Country AS c
    ON p.CountryID = c.CountryID
INNER JOIN dbo.WorkType AS wt
    ON p.WorkTypeID = wt.WorkTypeID
INNER JOIN dbo.ClinicalMeasurement AS cm
    ON p.PatientID = cm.PatientID
INNER JOIN dbo.LifestyleProfile AS lp
    ON p.PatientID = lp.PatientID
INNER JOIN dbo.RiskAssessment AS ra
    ON p.PatientID = ra.PatientID
INNER JOIN dbo.HealthRecommendation AS hr
    ON ra.RecommendationID = hr.RecommendationID
INNER JOIN dbo.RiskTier AS rt
    ON hr.RiskTierID = rt.RiskTierID
LEFT JOIN (
    SELECT PatientID, COUNT(*) AS ConditionCount
    FROM dbo.PatientCondition
    GROUP BY PatientID
) AS cc
    ON p.PatientID = cc.PatientID;
GO

-- VIEW 2: Updatable consultation queue enforcing DoctorConsultationNeeded = 1
-- Note: includes Low (349), Moderate (24,118), and High (12,112) = 36,579 patients.
CREATE OR ALTER VIEW dbo.vw_ConsultationQueue
AS
SELECT
    AssessmentID,
    PatientID,
    StrokeRiskScore,
    RecommendationID,
    DoctorConsultationNeeded
FROM dbo.RiskAssessment
WHERE DoctorConsultationNeeded = 1
WITH CHECK OPTION;
GO

-- VIEW 3: Data-quality view surfacing inverted or equal BP readings (934 rows)
CREATE OR ALTER VIEW dbo.vw_AnomalousBloodPressure
AS
SELECT
    cm.PatientID,
    c.CountryName,
    p.Age,
    cm.SystolicBP,
    cm.DiastolicBP,
    cm.PulsePressure,
    ra.StrokeRiskScore,
    rt.RiskLabel
FROM dbo.ClinicalMeasurement AS cm
INNER JOIN dbo.Patient AS p ON cm.PatientID = p.PatientID
INNER JOIN dbo.Country AS c ON p.CountryID = c.CountryID
INNER JOIN dbo.RiskAssessment AS ra ON cm.PatientID = ra.PatientID
INNER JOIN dbo.HealthRecommendation AS hr ON ra.RecommendationID = hr.RecommendationID
INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
WHERE cm.PulsePressure <= 0;
GO

-- TRIGGER 1: Enforce score/tier alignment (50001) and High-risk consult flag (50002)
CREATE OR ALTER TRIGGER dbo.trg_RiskAssessment_ValidateTier
ON dbo.RiskAssessment
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM INSERTED AS i
        INNER JOIN dbo.HealthRecommendation AS hr ON i.RecommendationID = hr.RecommendationID
        INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
        WHERE i.StrokeRiskScore < rt.MinScore
           OR i.StrokeRiskScore > rt.MaxScore
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, 'StrokeRiskScore falls outside the selected recommendation RiskTier range.', 1;
    END;

    IF EXISTS (
        SELECT 1
        FROM INSERTED AS i
        INNER JOIN dbo.HealthRecommendation AS hr ON i.RecommendationID = hr.RecommendationID
        INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
        WHERE rt.RiskLabel = 'High'
          AND i.DoctorConsultationNeeded = 0
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50002, 'High risk assessments must keep DoctorConsultationNeeded = 1.', 1;
    END;
END;
GO

-- TRIGGER 2: Audit updates to RiskAssessment score or consultation flag
CREATE OR ALTER TRIGGER dbo.trg_RiskAssessment_AuditChange
ON dbo.RiskAssessment
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.RiskAssessmentAuditLog
        (AssessmentID, OldScore, NewScore, OldConsultation, NewConsultation)
    SELECT
        i.AssessmentID,
        d.StrokeRiskScore,
        i.StrokeRiskScore,
        d.DoctorConsultationNeeded,
        i.DoctorConsultationNeeded
    FROM INSERTED AS i
    INNER JOIN DELETED AS d
        ON i.AssessmentID = d.AssessmentID
    WHERE i.StrokeRiskScore <> d.StrokeRiskScore
       OR i.DoctorConsultationNeeded <> d.DoctorConsultationNeeded;
END;
GO

-- SP 1: Age-interval summary with explicit range validation (THROW 50010)
CREATE OR ALTER PROCEDURE dbo.sp_AgeBandSummary
    @LowAge  INT,
    @HighAge INT
AS
BEGIN
    SET NOCOUNT ON;

    IF @LowAge IS NULL OR @HighAge IS NULL
       OR @LowAge < 18 OR @HighAge <= @LowAge OR @HighAge > 121
    BEGIN
        THROW 50010, 'Invalid age interval. Use 18 <= LowAge < HighAge <= 121.', 1;
    END;

    SELECT
        @LowAge  AS LowAge,
        @HighAge AS HighAge,
        COUNT(*) AS PatientCount,
        SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) AS HighRiskCount,
        CAST(100.0 * SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(5,2)) AS HighRiskPct,
        CAST(AVG(CAST(StrokeRiskScore AS DECIMAL(6,2))) AS DECIMAL(5,2)) AS AvgRiskScore
    FROM dbo.vw_PatientStrokeCohort
    WHERE Age >= @LowAge AND Age < @HighAge;
END;
GO

-- SP 2: Atomic risk assessment update (triggers validate tier and write audit log)
CREATE OR ALTER PROCEDURE dbo.sp_UpdatePatientRiskAssessment
    @PatientID                INT,
    @NewScore                 TINYINT,
    @NewRecommendationID      TINYINT,
    @DoctorConsultationNeeded BIT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.RiskAssessment WHERE PatientID = @PatientID)
            THROW 50011, 'No RiskAssessment row found for the given PatientID.', 1;

        UPDATE dbo.RiskAssessment
        SET StrokeRiskScore = @NewScore,
            RecommendationID = @NewRecommendationID,
            DoctorConsultationNeeded = @DoctorConsultationNeeded
        WHERE PatientID = @PatientID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- SP 3: Atomic positive condition registration with duplicate protection
CREATE OR ALTER PROCEDURE dbo.sp_AddPatientCondition
    @PatientID   INT,
    @ConditionID TINYINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.Patient WHERE PatientID = @PatientID)
            THROW 50012, 'PatientID does not exist.', 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.ConditionType WHERE ConditionID = @ConditionID)
            THROW 50013, 'ConditionID does not exist.', 1;

        IF EXISTS (
            SELECT 1 FROM dbo.PatientCondition
            WHERE PatientID = @PatientID AND ConditionID = @ConditionID
        )
            THROW 50014, 'Condition is already recorded for this patient.', 1;

        INSERT INTO dbo.PatientCondition (PatientID, ConditionID)
        VALUES (@PatientID, @ConditionID);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- SP 4: Atomic complete patient registration (enforces mandatory 1:1 tables)
CREATE OR ALTER PROCEDURE dbo.sp_RegisterCompletePatient
    @PatientID                INT,
    @Age                      TINYINT       = NULL,
    @Gender                   VARCHAR(10),
    @CountryID                TINYINT,
    @WorkTypeID               TINYINT,
    @ResidenceType            VARCHAR(10),
    @AirPollutionExposure     VARCHAR(10),
    @HeightCm                 DECIMAL(5,1)  = NULL,
    @WeightKg                 DECIMAL(5,1)  = NULL,
    @BMI                      DECIMAL(4,1),
    @SystolicBP               SMALLINT,
    @DiastolicBP              SMALLINT,
    @HeartRate                SMALLINT,
    @SmokingStatus            VARCHAR(10),
    @AlcoholConsumption       VARCHAR(15),
    @PhysicalActivityLevel    VARCHAR(10),
    @StressLevel              VARCHAR(10),
    @DietQuality              VARCHAR(10),
    @StrokeRiskScore          TINYINT,
    @RecommendationID         TINYINT,
    @DoctorConsultationNeeded BIT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @StartedTran BIT = 0;
    BEGIN TRY
        IF @@TRANCOUNT = 0
        BEGIN
            BEGIN TRANSACTION;
            SET @StartedTran = 1;
        END
        ELSE
            SAVE TRANSACTION sp_RegPatient;

        INSERT INTO dbo.Patient
            (PatientID, Age, Gender, CountryID, WorkTypeID, ResidenceType, AirPollutionExposure)
        VALUES
            (@PatientID, @Age, @Gender, @CountryID, @WorkTypeID, @ResidenceType, @AirPollutionExposure);

        INSERT INTO dbo.ClinicalMeasurement
            (PatientID, HeightCm, WeightKg, BMI, SystolicBP, DiastolicBP, HeartRate)
        VALUES
            (@PatientID, @HeightCm, @WeightKg, @BMI, @SystolicBP, @DiastolicBP, @HeartRate);

        INSERT INTO dbo.LifestyleProfile
            (PatientID, SmokingStatus, AlcoholConsumption, PhysicalActivityLevel, StressLevel, DietQuality)
        VALUES
            (@PatientID, @SmokingStatus, @AlcoholConsumption, @PhysicalActivityLevel, @StressLevel, @DietQuality);

        INSERT INTO dbo.RiskAssessment
            (PatientID, StrokeRiskScore, RecommendationID, DoctorConsultationNeeded)
        VALUES
            (@PatientID, @StrokeRiskScore, @RecommendationID, @DoctorConsultationNeeded);

        IF @StartedTran = 1
            COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @StartedTran = 1 AND @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        ELSE IF @StartedTran = 0 AND XACT_STATE() = 1
            ROLLBACK TRANSACTION sp_RegPatient;
        THROW;
    END CATCH;
END;
GO

PRINT '=== 05_BusinessRules.sql completed successfully. ===';
GO
