USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;


DECLARE @n  DECIMAL(6,2) = dbo.sfNominalWallMm(3);
DECLARE @ca DECIMAL(4,1) = dbo.sfCorrosionAllowanceMm(3);
SELECT  @n AS Nominal, @ca AS Ca,
        dbo.sfInspectionResult(3, @n)                     AS Expect_OK,
        dbo.sfInspectionResult(3, @n * 0.80)              AS Expect_Warning,
        dbo.sfInspectionResult(3, @n * 0.875 - @ca - 0.1) AS Expect_BelowMin,
        dbo.sfInspectionResult(999, 5)                    AS Expect_NULL_NoSegment,
        dbo.sfInspectionResult(3, 0)                      AS Expect_NULL_ZeroWall;

SELECT  i.SegmentId, i.WallThicknessMm, i.Result AS Stored,
        dbo.sfInspectionResult(i.SegmentId, i.WallThicknessMm) AS Computed
FROM dbo.Inspection AS i;

ROLLBACK TRANSACTION;   -- alles zurueck