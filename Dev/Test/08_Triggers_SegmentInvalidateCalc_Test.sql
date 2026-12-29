USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;

SELECT 'vorher'      AS Schritt, SegmentId, OperatingCaseId FROM dbo.CalcResult WHERE SegmentId = 4;  -- 2 Zeilen

-- Test A: nur Name aendern -> Ergebnisse bleiben
UPDATE dbo.Segment SET Name = N'Test' WHERE SegmentId = 4;
SELECT 'nach Name'   AS Schritt, SegmentId, OperatingCaseId FROM dbo.CalcResult WHERE SegmentId = 4;  -- 2 Zeilen

-- Test B: Laenge aendern (80 -> 100) -> Ergebnisse von Segment 4 geloescht
UPDATE dbo.Segment SET LengthM = 100 WHERE SegmentId = 4;
SELECT 'nach Laenge' AS Schritt, SegmentId, OperatingCaseId FROM dbo.CalcResult WHERE SegmentId = 4;  -- 0 Zeilen
SELECT 'Rest'        AS Schritt, COUNT(*) AS Anzahl FROM dbo.CalcResult;                              -- 2 (Segment 3)

ROLLBACK TRANSACTION;   -- alles zurueck
SELECT 'danach' AS Schritt, COUNT(*) AS Anzahl FROM dbo.CalcResult;                                   -- 4