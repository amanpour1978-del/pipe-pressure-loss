USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;

SELECT s.SegmentId, pc.Code, dbo.sfCorrosionAllowanceMm(s.SegmentId) AS CaMm
FROM dbo.Segment AS s 
JOIN dbo.PipeClass AS pc ON pc.PipeClassId = s.PipeClassId;
-- A1B -> 1.5 , A2B -> 3.0
SELECT dbo.sfCorrosionAllowanceMm(999) AS Expect_NULL;

ROLLBACK TRANSACTION;   -- alles zurueck