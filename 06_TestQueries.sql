/*==============================================================================
  CENG 351 - DBMS Course Project
  System:  StrokeRiskDB (Stroke Risk Screening & Cohort Analytics Database)
  DBMS:    Microsoft SQL Server (T-SQL)
  File:    06_TestQueries.sql
  Run:     Step 6 of 6 — (A) sys.* catalog & 1:1 checks (A1-A6)
                         (B) Positive rollback tests (P01-P04)
                         (C) Negative TRY...CATCH tests (N01-N09)
                         (D) 12 analytical queries (Q01-Q12)
==============================================================================*/

USE StrokeRiskDB;
GO

SET NOCOUNT ON;
GO

/*==============================================================================
  SECTION A: STRUCTURAL AND ROW-COUNT VERIFICATION (sys.* catalog)
==============================================================================*/
PRINT '--- [A1] TABLE ROW COUNTS ---';
SELECT t.name AS TableName, SUM(p.rows) AS TotalRows
FROM sys.tables AS t
INNER JOIN sys.partitions AS p ON t.object_id = p.object_id
WHERE p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY t.name;

PRINT '--- [A2] FOREIGN KEY CONSTRAINTS ---';
SELECT
    fk.name AS ForeignKeyName,
    OBJECT_NAME(fk.parent_object_id) AS ChildTable,
    COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS ChildColumn,
    OBJECT_NAME(fk.referenced_object_id) AS ParentTable,
    fk.delete_referential_action_desc AS OnDeleteAction
FROM sys.foreign_keys AS fk
INNER JOIN sys.foreign_key_columns AS fkc ON fk.object_id = fkc.constraint_object_id
ORDER BY ChildTable, ForeignKeyName;

PRINT '--- [A3] CHECK CONSTRAINTS ---';
SELECT OBJECT_NAME(parent_object_id) AS TableName, name AS CheckConstraintName, definition
FROM sys.check_constraints
ORDER BY TableName, CheckConstraintName;

PRINT '--- [A4] NONCLUSTERED AND COVERING INDEXES ---';
SELECT OBJECT_NAME(i.object_id) AS TableName, i.name AS IndexName, i.type_desc AS IndexType
FROM sys.indexes AS i
INNER JOIN sys.tables AS t ON i.object_id = t.object_id
WHERE i.index_id > 1 AND i.is_primary_key = 0 AND i.is_unique_constraint = 0
ORDER BY TableName, IndexName;

PRINT '--- [A5] VIEWS, TRIGGERS, AND STORED PROCEDURES ---';
SELECT type_desc AS ObjectType, name AS ObjectName
FROM sys.objects
WHERE type IN ('V', 'TR', 'P')
ORDER BY type_desc, name;

PRINT '--- [A6] MANDATORY 1:1 COMPLETENESS CHECK (EXPECT 0 ROWS) ---';
SELECT p.PatientID
FROM dbo.Patient AS p
LEFT JOIN dbo.ClinicalMeasurement AS cm ON p.PatientID = cm.PatientID
LEFT JOIN dbo.LifestyleProfile AS lp ON p.PatientID = lp.PatientID
LEFT JOIN dbo.RiskAssessment AS ra ON p.PatientID = ra.PatientID
WHERE cm.PatientID IS NULL
   OR lp.PatientID IS NULL
   OR ra.PatientID IS NULL;
GO

/*==============================================================================
  SECTION B: POSITIVE TESTS P01-P04 (ALL ROLLED BACK TO KEEP SOURCE CLEAN)
==============================================================================*/
PRINT '--- [B] POSITIVE TEST CASES (P01-P04) ---';

-- P01: Register complete Patient 50001 atomically via SP and roll back cleanly
BEGIN TRY
    BEGIN TRANSACTION;
        EXEC dbo.sp_RegisterCompletePatient
            @PatientID = 50001, @Age = 55, @Gender = 'Female',
            @CountryID = 1, @WorkTypeID = 2, @ResidenceType = 'Urban', @AirPollutionExposure = 'Medium',
            @HeightCm = 165.0, @WeightKg = 68.0, @BMI = 25.0,
            @SystolicBP = 128, @DiastolicBP = 82, @HeartRate = 74,
            @SmokingStatus = 'Never', @AlcoholConsumption = 'Never',
            @PhysicalActivityLevel = 'Moderate', @StressLevel = 'Low', @DietQuality = 'Healthy',
            @StrokeRiskScore = 28, @RecommendationID = 1, @DoctorConsultationNeeded = 0;
        PRINT 'PASS [P01] sp_RegisterCompletePatient inserted Patient 50001 across 4 tables (rolled back).';
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT 'FAIL [P01] Unexpected error: ' + ERROR_MESSAGE();
END CATCH;

-- P02: Update Patient 1 assessment via SP and verify audit trigger row (via AssessmentID join)
BEGIN TRY
    BEGIN TRANSACTION;
        DECLARE @HighRecID TINYINT = (
            SELECT TOP (1) hr.RecommendationID
            FROM dbo.HealthRecommendation AS hr
            INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
            WHERE rt.RiskLabel = 'High'
            ORDER BY hr.RecommendationID
        );
        EXEC dbo.sp_UpdatePatientRiskAssessment
            @PatientID = 1, @NewScore = 72, @NewRecommendationID = @HighRecID, @DoctorConsultationNeeded = 1;
        IF EXISTS (
            SELECT 1
            FROM dbo.RiskAssessmentAuditLog AS al
            INNER JOIN dbo.RiskAssessment AS ra ON al.AssessmentID = ra.AssessmentID
            WHERE ra.PatientID = 1 AND al.NewScore = 72
        )
            PRINT 'PASS [P02] sp_UpdatePatientRiskAssessment updated score and logged audit row (rolled back).';
        ELSE
            PRINT 'FAIL [P02] Audit row not found.';
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT 'FAIL [P02] Unexpected error: ' + ERROR_MESSAGE();
END CATCH;

-- P03: Add condition to Patient 1 inside SAVE TRANSACTION BeforeCond
BEGIN TRY
    BEGIN TRANSACTION;
        SAVE TRANSACTION BeforeCond;
        EXEC dbo.sp_AddPatientCondition @PatientID = 1, @ConditionID = 4;
        IF EXISTS (SELECT 1 FROM dbo.PatientCondition WHERE PatientID = 1 AND ConditionID = 4)
            PRINT 'PASS [P03] sp_AddPatientCondition linked Hypertension to Patient 1 (savepoint rolled back).';
        ELSE
            PRINT 'FAIL [P03] Condition row missing.';
        ROLLBACK TRANSACTION BeforeCond;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT 'FAIL [P03] Unexpected error: ' + ERROR_MESSAGE();
END CATCH;

-- P04: Temporarily populate Patient 25 missing HeightCm and restore NULL with ROLLBACK
BEGIN TRY
    BEGIN TRANSACTION;
        UPDATE dbo.ClinicalMeasurement SET HeightCm = 170.0 WHERE PatientID = 25;
        DECLARE @TempH DECIMAL(5,1) = (SELECT HeightCm FROM dbo.ClinicalMeasurement WHERE PatientID = 25);
    ROLLBACK TRANSACTION;
    DECLARE @RestoredH DECIMAL(5,1) = (SELECT HeightCm FROM dbo.ClinicalMeasurement WHERE PatientID = 25);
    IF @TempH = 170.0 AND @RestoredH IS NULL
        PRINT 'PASS [P04] Temporary HeightCm update (170.0) restored to NULL by ROLLBACK.';
    ELSE
        PRINT 'FAIL [P04] Rollback restoration check failed.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT 'FAIL [P04] Unexpected error: ' + ERROR_MESSAGE();
END CATCH;
GO

/*==============================================================================
  SECTION C: NEGATIVE TESTS N01-N09 (STRICT ERROR_NUMBER CHECKS + ROLLBACK)
==============================================================================*/
PRINT '--- [C] NEGATIVE TEST CASES (N01-N09) ---';

-- N01: Negative BMI (CK Error 547)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.ClinicalMeasurement SET BMI = -5.0 WHERE PatientID = 1;
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N01] CK_Clinical_BMI did not reject negative BMI.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT 'PASS [N01] Negative BMI rejected with expected Error 547.';
END CATCH;

-- N02: Out-of-range Age (CK Error 547)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Patient SET Age = 150 WHERE PatientID = 1;
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N02] CK_Patient_Age did not reject Age = 150.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT 'PASS [N02] Invalid Age rejected with expected Error 547.';
END CATCH;

-- N03: Unknown PatientID in PatientCondition (FK Error 547)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.PatientCondition (PatientID, ConditionID) VALUES (999999, 1);
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N03] FK_PatientCondition_Patient did not reject unknown PatientID.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT 'PASS [N03] Unknown PatientID rejected with expected Error 547.';
END CATCH;

-- N04: Duplicate (PatientID, ConditionID) pair (PK Error 2627)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.PatientCondition (PatientID, ConditionID) VALUES (2, 8);
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N04] PK_PatientCondition did not reject duplicate condition pair.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 2627 THROW;
    PRINT 'PASS [N04] Duplicate (2, 8) rejected with expected Error 2627.';
END CATCH;

-- N05: Second RiskAssessment for Patient 1 (UQ Error 2627)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.RiskAssessment (PatientID, StrokeRiskScore, RecommendationID, DoctorConsultationNeeded)
    VALUES (1, 47, 1, 1);
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N05] UQ_RiskAssessment_PatientID did not reject duplicate assessment.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 2627 THROW;
    PRINT 'PASS [N05] Duplicate assessment rejected with expected Error 2627.';
END CATCH;

-- N06: Score/RiskTier mismatch via trigger (THROW 50001)
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @LowRecID TINYINT = (
        SELECT TOP (1) hr.RecommendationID
        FROM dbo.HealthRecommendation AS hr
        INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
        WHERE rt.RiskLabel = 'Low'
        ORDER BY hr.RecommendationID
    );
    UPDATE dbo.RiskAssessment SET StrokeRiskScore = 85, RecommendationID = @LowRecID WHERE PatientID = 1;
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N06] trg_RiskAssessment_ValidateTier did not block score/tier mismatch.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 50001 THROW;
    PRINT 'PASS [N06] Score/tier mismatch rejected with expected Error 50001.';
END CATCH;

-- N07: High risk without consultation flag via trigger (THROW 50002)
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @HighRec2 TINYINT = (
        SELECT TOP (1) hr.RecommendationID
        FROM dbo.HealthRecommendation AS hr
        INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
        WHERE rt.RiskLabel = 'High'
        ORDER BY hr.RecommendationID
    );
    UPDATE dbo.RiskAssessment
    SET StrokeRiskScore = 80, RecommendationID = @HighRec2, DoctorConsultationNeeded = 0
    WHERE PatientID = 1;
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N07] trg_RiskAssessment_ValidateTier did not block High risk with consultation = 0.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 50002 THROW;
    PRINT 'PASS [N07] High risk without consultation rejected with expected Error 50002.';
END CATCH;

-- N08: View WITH CHECK OPTION blocks clearing DoctorConsultationNeeded (Error 550)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.vw_ConsultationQueue SET DoctorConsultationNeeded = 0 WHERE PatientID = 1;
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N08] vw_ConsultationQueue WITH CHECK OPTION did not block update.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 550 THROW;
    PRINT 'PASS [N08] View WITH CHECK OPTION rejected clearing consultation flag (Error 550).';
END CATCH;

-- N09: Inverted age interval in SP (THROW 50010)
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_AgeBandSummary @LowAge = 80, @HighAge = 60;
    ROLLBACK TRANSACTION;
    THROW 51000, 'FAIL [N09] sp_AgeBandSummary did not reject inverted range.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 50010 THROW;
    PRINT 'PASS [N09] Inverted age interval rejected with expected Error 50010.';
END CATCH;
GO

/*==============================================================================
  SECTION D: 12 ANALYTICAL SQL QUERIES (Q01-Q12)
==============================================================================*/

-- Q01: Cohort totals by RiskLabel
PRINT '--- [Q01] COHORT TOTALS BY RISK TIER ---';
SELECT
    RiskLabel,
    COUNT(*) AS PatientCount,
    CAST(100.0 * COUNT(*) / (SELECT COUNT(*) FROM dbo.Patient) AS DECIMAL(5,2)) AS PctOfCohort,
    SUM(CASE WHEN DoctorConsultationNeeded = 1 THEN 1 ELSE 0 END) AS ConsultYesCount,
    CAST(AVG(CAST(StrokeRiskScore AS DECIMAL(6,2))) AS DECIMAL(5,2)) AS AvgScore
FROM dbo.vw_PatientStrokeCohort
GROUP BY RiskLabel, RiskTierID
ORDER BY RiskTierID;

-- Q02: Missingness audit across core columns (shows why incomplete rows are kept)
PRINT '--- [Q02] MISSINGNESS AUDIT (INCOMPLETE ROWS) ---';
SELECT
    SUM(CASE WHEN Age IS NULL OR HeightCm IS NULL OR WeightKg IS NULL
               OR BloodGlucose IS NULL OR HbA1c IS NULL OR TotalCholesterol IS NULL
               OR HDL IS NULL OR LDL IS NULL OR Triglycerides IS NULL
               OR SleepHours IS NULL OR MedicationAdherence IS NULL
               OR ExerciseHoursPerWeek IS NULL OR DailyWalkingMinutes IS NULL
             THEN 1 ELSE 0 END) AS IncompleteRows,
    SUM(CASE WHEN RiskLabel = 'High'
              AND (Age IS NULL OR HeightCm IS NULL OR WeightKg IS NULL
                   OR BloodGlucose IS NULL OR HbA1c IS NULL OR TotalCholesterol IS NULL
                   OR HDL IS NULL OR LDL IS NULL OR Triglycerides IS NULL
                   OR SleepHours IS NULL OR MedicationAdherence IS NULL
                   OR ExerciseHoursPerWeek IS NULL OR DailyWalkingMinutes IS NULL)
             THEN 1 ELSE 0 END) AS IncompleteHighRiskRows,
    SUM(CASE WHEN Age IS NULL THEN 1 ELSE 0 END) AS MissingAgeRows,
    SUM(CASE WHEN HeightCm IS NULL THEN 1 ELSE 0 END) AS MissingHeightRows,
    SUM(CASE WHEN MedicationAdherence IS NULL THEN 1 ELSE 0 END) AS MissingAdherenceRows
FROM dbo.vw_PatientStrokeCohort;

-- Q03: LEFT JOIN + NOT EXISTS: patients with zero recorded conditions
PRINT '--- [Q03] PATIENTS WITH ZERO RECORDED CONDITIONS ---';
SELECT COUNT(*) AS ZeroConditionPatients
FROM dbo.Patient AS p
LEFT JOIN dbo.PatientCondition AS pc ON p.PatientID = pc.PatientID
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.PatientCondition AS x WHERE x.PatientID = p.PatientID
);

-- Q04: High-risk rate by individual condition
PRINT '--- [Q04] HIGH-RISK RATE BY CONDITION ---';
SELECT
    ct.ConditionName,
    ct.ConditionCategory,
    COUNT(*) AS PatientCount,
    SUM(CASE WHEN rt.RiskLabel = 'High' THEN 1 ELSE 0 END) AS HighRiskCount,
    CAST(100.0 * SUM(CASE WHEN rt.RiskLabel = 'High' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS HighRiskPct,
    CAST(AVG(CAST(ra.StrokeRiskScore AS DECIMAL(6,2))) AS DECIMAL(5,2)) AS AvgScore
FROM dbo.ConditionType AS ct
INNER JOIN dbo.PatientCondition AS pc ON ct.ConditionID = pc.ConditionID
INNER JOIN dbo.RiskAssessment AS ra ON pc.PatientID = ra.PatientID
INNER JOIN dbo.HealthRecommendation AS hr ON ra.RecommendationID = hr.RecommendationID
INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
GROUP BY ct.ConditionID, ct.ConditionName, ct.ConditionCategory
ORDER BY HighRiskPct DESC;

-- Q05: Risk escalation by total condition count (0..6)
PRINT '--- [Q05] HIGH-RISK RATE BY CONDITION COUNT ---';
SELECT
    ConditionCount,
    COUNT(*) AS PatientCount,
    SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) AS HighRiskCount,
    CAST(100.0 * SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS HighRiskPct,
    CAST(AVG(CAST(StrokeRiskScore AS DECIMAL(6,2))) AS DECIMAL(5,2)) AS AvgScore
FROM dbo.vw_PatientStrokeCohort
GROUP BY ConditionCount
ORDER BY ConditionCount;

-- Q06: Country ranking (HAVING COUNT(*) >= 1000)
PRINT '--- [Q06] COUNTRY HIGH-RISK RANKING ---';
SELECT
    CountryName,
    COUNT(*) AS PatientCount,
    CAST(100.0 * SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS HighRiskPct,
    CAST(AVG(CAST(StrokeRiskScore AS DECIMAL(6,2))) AS DECIMAL(5,2)) AS AvgScore
FROM dbo.vw_PatientStrokeCohort
GROUP BY CountryName
HAVING COUNT(*) >= 1000
ORDER BY HighRiskPct DESC, CountryName;

-- Q07: Lifestyle and environmental risk factors (UNION ALL summary)
PRINT '--- [Q07] LIFESTYLE AND ENVIRONMENTAL FACTORS ---';
SELECT 'SmokingStatus' AS Factor, SmokingStatus AS Category, COUNT(*) AS PatientCount,
       CAST(100.0 * SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS HighRiskPct
FROM dbo.vw_PatientStrokeCohort GROUP BY SmokingStatus
UNION ALL
SELECT 'MedicationAdherence', ISNULL(MedicationAdherence, 'NULL (Missing)'), COUNT(*),
       CAST(100.0 * SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2))
FROM dbo.vw_PatientStrokeCohort GROUP BY ISNULL(MedicationAdherence, 'NULL (Missing)')
UNION ALL
SELECT 'AirPollutionExposure', AirPollutionExposure, COUNT(*),
       CAST(100.0 * SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2))
FROM dbo.vw_PatientStrokeCohort GROUP BY AirPollutionExposure
UNION ALL
SELECT 'ResidenceType', ResidenceType, COUNT(*),
       CAST(100.0 * SUM(CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2))
FROM dbo.vw_PatientStrokeCohort GROUP BY ResidenceType
ORDER BY Factor, HighRiskPct DESC;

-- Q08: Nested query (> AVG): patients with BloodGlucose above cohort mean
PRINT '--- [Q08] PATIENTS WITH BLOOD GLUCOSE ABOVE OVERALL MEAN ---';
SELECT
    rt.RiskLabel,
    COUNT(*) AS PatientCount,
    CAST(AVG(cm.BloodGlucose) AS DECIMAL(6,2)) AS MeanGlucose
FROM dbo.ClinicalMeasurement AS cm
INNER JOIN dbo.RiskAssessment AS ra ON cm.PatientID = ra.PatientID
INNER JOIN dbo.HealthRecommendation AS hr ON ra.RecommendationID = hr.RecommendationID
INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
WHERE cm.BloodGlucose > (SELECT AVG(BloodGlucose) FROM dbo.ClinicalMeasurement WHERE BloodGlucose IS NOT NULL)
GROUP BY rt.RiskLabel, rt.RiskTierID
ORDER BY rt.RiskTierID;

-- Q09: Data-quality view surfacing inverted or equal BP readings (934 rows)
PRINT '--- [Q09] ANOMALOUS BLOOD PRESSURE SUMMARY ---';
SELECT
    CASE WHEN PulsePressure < 0 THEN 'Inverted (Systolic < Diastolic)' ELSE 'Equal (Systolic = Diastolic)' END AS AnomalyType,
    COUNT(*) AS PatientCount
FROM dbo.vw_AnomalousBloodPressure
GROUP BY CASE WHEN PulsePressure < 0 THEN 'Inverted (Systolic < Diastolic)' ELSE 'Equal (Systolic = Diastolic)' END;

-- Q10: Recommendation frequency with RiskTier join
PRINT '--- [Q10] RECOMMENDATION DISTRIBUTION ---';
SELECT rt.RiskLabel, hr.RecommendationText, COUNT(*) AS PatientCount
FROM dbo.RiskAssessment AS ra
INNER JOIN dbo.HealthRecommendation AS hr ON ra.RecommendationID = hr.RecommendationID
INNER JOIN dbo.RiskTier AS rt ON hr.RiskTierID = rt.RiskTierID
GROUP BY rt.RiskTierID, rt.RiskLabel, hr.RecommendationText
ORDER BY rt.RiskTierID, PatientCount DESC;

-- Q11: Held-out SQL risk rule (PatientID % 5 = 0; age decade + capped ConditionCount)
PRINT '--- [Q11] HELD-OUT SQL CLASSIFICATION EVALUATION ---';
WITH SplitData AS (
    SELECT
        PatientID,
        CASE WHEN Age IS NULL THEN -1 ELSE Age / 10 END AS AgeBand,
        CASE WHEN ConditionCount >= 4 THEN 4 ELSE ConditionCount END AS CondBand,
        CASE WHEN RiskLabel = 'High' THEN 1 ELSE 0 END AS IsHigh
    FROM dbo.vw_PatientStrokeCohort
),
Training AS (
    SELECT AgeBand, CondBand, AVG(1.0 * IsHigh) AS HighFraction
    FROM SplitData
    WHERE PatientID % 5 <> 0
    GROUP BY AgeBand, CondBand
),
BaseRate AS (
    SELECT AVG(1.0 * IsHigh) AS Cutoff
    FROM SplitData
    WHERE PatientID % 5 <> 0
),
Scored AS (
    SELECT
        t.IsHigh,
        CASE WHEN ISNULL(tr.HighFraction, 0.0) > b.Cutoff THEN 1 ELSE 0 END AS PredHigh
    FROM SplitData AS t
    LEFT JOIN Training AS tr ON t.AgeBand = tr.AgeBand AND t.CondBand = tr.CondBand
    CROSS JOIN BaseRate AS b
    WHERE t.PatientID % 5 = 0
),
Counts AS (
    SELECT
        SUM(IsHigh * PredHigh) AS TP,
        SUM(IsHigh * (1 - PredHigh)) AS FN,
        SUM((1 - IsHigh) * PredHigh) AS FP,
        SUM((1 - IsHigh) * (1 - PredHigh)) AS TN
    FROM Scored
)
SELECT
    TP, FN, FP, TN,
    CAST(100.0 * (TP + TN) / (TP + FN + FP + TN) AS DECIMAL(5,2)) AS AccuracyPct,
    CAST(100.0 * TP / NULLIF(TP + FN, 0) AS DECIMAL(5,2)) AS RecallPct,
    CAST(100.0 * TP / NULLIF(TP + FP, 0) AS DECIMAL(5,2)) AS PrecisionPct,
    CAST(100.0 * (TN + FP) / (TP + FN + FP + TN) AS DECIMAL(5,2)) AS AlwaysZeroPct
FROM Counts;

-- Q12: Stored procedure execution for seniors aged [60, 80)
PRINT '--- [Q12] SP: dbo.sp_AgeBandSummary (60, 80) ---';
EXEC dbo.sp_AgeBandSummary @LowAge = 60, @HighAge = 80;

PRINT '=== 06_TestQueries.sql completed successfully. ===';
GO
