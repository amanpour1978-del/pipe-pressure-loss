/* =============================================================================
   Projekt     : PipingHydraulics - Rohrleitungs- und Hydraulikdatenbank
   Skript      : 01_CreateDatabase.sql
   Autor       : Mohammad (Arad) Amanpour
   Erstellt am : 2026-12-09
   Beschreibung: Legt die Datenbank PipingHydraulics an.
                 Dateien werden im Standardordner der SQL-Server-Instanz abgelegt.
   ============================================================================= */

USE master;
GO


IF DB_ID(N'PipingHydraulics') IS NULL
BEGIN
    CREATE DATABASE PipingHydraulics;
END
GO


SELECT name, collation_name
FROM sys.databases
WHERE name = N'PipingHydraulics';
GO
