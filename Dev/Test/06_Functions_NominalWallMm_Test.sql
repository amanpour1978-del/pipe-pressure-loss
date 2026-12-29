USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;

SELECT dbo.sfNominalWallMm(1)   AS Wall_Seg1;    -- a number
SELECT dbo.sfNominalWallMm(999) AS Wall_Missing; -- NULL
-- cross-check: should show the same number for each segment
SELECT s.SegmentId, s.Nps, s.Schedule, dbo.sfNominalWallMm(s.SegmentId) AS WallMm
FROM dbo.Segment AS s
order by SegmentId;

ROLLBACK TRANSACTION;   -- alles zurueck