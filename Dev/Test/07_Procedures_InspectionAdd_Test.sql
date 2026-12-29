USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;

DECLARE @msg NVARCHAR(400), @rc INT;

-- T1: gueltig -> 0, Warning (6", Nenn 7.11, Grenze 6.22 / 4.72)
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'Katrin Weber', @WallThicknessMm = 5.50,
     @InspectionDate = '20261201', @Message = @msg OUTPUT;
SELECT 'T1' AS Test, @rc AS Rc, @msg AS Msg;

-- T2: Pruefer leer -> 1
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'   ', @WallThicknessMm = 5.50, @Message = @msg OUTPUT;
SELECT 'T2', @rc, @msg;

-- T3: Segment unbekannt -> 2
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'999-XX-999', @Seq = 1,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 5.50, @Message = @msg OUTPUT;
SELECT 'T3', @rc, @msg;

-- T4: Datum in der Zukunft -> 3
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 5.50,
     @InspectionDate = '20991231', @Message = @msg OUTPUT;
SELECT 'T4', @rc, @msg;

-- T5: Tippfehler 55.0 statt 5.50 -> 4
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 55.0, @Message = @msg OUTPUT;
SELECT 'T5', @rc, @msg;

-- T6: doppelt (existiert aus Beispieldaten) -> 5
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-001', @Seq = 1,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 7.90,
     @InspectionDate = '20240315', @Message = @msg OUTPUT;
SELECT 'T6', @rc, @msg;

SELECT COUNT(*) AS Anzahl_im_Test FROM dbo.Inspection;   -- 6 (5 + T1)


SELECT COUNT(*) AS Anzahl_danach FROM dbo.Inspection;    -- wieder 5

SELECT @@TRANCOUNT AS OffeneTransaktionen;                       -- 0

SELECT name, type_desc, modify_date
FROM sys.objects
WHERE name IN (N'sfNominalWallMm', N'sfCorrosionAllowanceMm',
               N'sfInspectionResult', N'uspInspectionAdd');      -- 4 rows

SELECT SegmentId, WallThicknessMm, Result,
       dbo.sfInspectionResult(SegmentId, WallThicknessMm) AS Computed
FROM dbo.Inspection;                                             -- OK, OK, OK, Warning, OK


ROLLBACK TRANSACTION;   -- alles zurueck