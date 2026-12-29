USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;

-- Test 1: Sicht -> genau 1 Zeile: U-100 | A1B | 6 | 235.00
SELECT * FROM dbo.vwPipeClassLength;

-- Test 2: Gegenprobe OHNE HAVING -> 2 Zeilen (A2B mit 168.00 erscheint)
--         beweist, dass HAVING die Gruppe A2B herausfiltert
SELECT  pu.Code AS UnitCode, pc.Code AS PipeClassCode,
        COUNT(DISTINCT s.SegmentId) AS SegmentCount,
        SUM(s.LengthM)              AS TotalLengthM
FROM dbo.Segment AS s
JOIN dbo.Line      AS l  ON l.LineId       = s.LineId
JOIN dbo.PlantUnit AS pu ON pu.PlantUnitId = l.PlantUnitId
JOIN dbo.PipeClass AS pc ON pc.PipeClassId = s.PipeClassId
GROUP BY pu.Code, pc.Code;

-- Test 3: Vergleich mit der Tabellenwertfunktion (gleiche Logik, Grenze als Parameter)
SELECT * FROM dbo.tfPipeClassLength(200);   -- identisch mit Test 1


ROLLBACK TRANSACTION;   -- alles zurueck