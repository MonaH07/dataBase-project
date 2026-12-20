/*==============================================================================
  CENG 351 - DBMS Course Project
  System:  StrokeRiskDB (Stroke Risk Screening & Cohort Analytics Database)
  DBMS:    Microsoft SQL Server (T-SQL)
  File:    01_CreateDatabase.sql
  Run:     Step 1 of 6 — Non-destructive database creation.
           If you intentionally want a clean reset, uncomment the optional
           DROP DATABASE block below before running.
==============================================================================*/

USE master;
GO

/*
-- Optional destructive reset (uncomment ONLY if you want to erase existing data):
IF DB_ID(N'StrokeRiskDB') IS NOT NULL
BEGIN
    ALTER DATABASE StrokeRiskDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE StrokeRiskDB;
END;
GO
*/

IF DB_ID(N'StrokeRiskDB') IS NULL
BEGIN
    CREATE DATABASE StrokeRiskDB;
END;
GO

USE StrokeRiskDB;
GO

PRINT '=== 01_CreateDatabase.sql completed successfully. ===';
GO
