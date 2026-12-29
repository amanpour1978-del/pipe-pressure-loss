USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;

SELECT *
FROM dbo.vwSegmentInput
WHERE LineNumber = N'100-CW-002' AND CaseName = N'Normal'
ORDER BY Seq;

ROLLBACK TRANSACTION;   -- alles zurueck