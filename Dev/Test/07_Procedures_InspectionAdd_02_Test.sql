/* =============================================================================
   Projekt     : PipingHydraulics
   Skript      : 07_Procedures_InspectionAdd_Test.sql
   Beschreibung: Tests fuer uspInspectionAdd + Konsistenz der Beispieldaten
   Ausfuehrung : nach 08_Triggers.sql (alle Objekte muessen existieren)
   ============================================================================= */
USE PipingHydraulics;
GO

/* ---------------- Teil 1: Prozedur-Tests (in Transaktion -> ROLLBACK) ---------------- */
SET XACT_ABORT ON;      -- Fehler -> sofort Abbruch + automatisch ROLLBACK
BEGIN TRANSACTION;

DECLARE @msg NVARCHAR(400), @rc INT;

-- Ausgangszustand
SELECT 'vorher' AS Test, LineNumber, Status, NextInspection
FROM dbo.Line WHERE LineNumber IN (N'100-CW-002', N'100-CW-003');
-- 100-CW-002 In Service 2030-06-20 | 100-CW-003 In Service 2030-06-20

-- T1: gueltig -> 0, Warning (5.50 zwischen 4.72 und 6.22)
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'Katrin Weber', @WallThicknessMm = 5.50,
     @InspectionDate = '20261201', @Message = @msg OUTPUT;
SELECT 'T1' AS Test, @rc AS Rc, @msg AS Msg;
SELECT 'nach T1' AS Test, LineNumber, Status, NextInspection
FROM dbo.Line WHERE LineNumber = N'100-CW-002';            -- In Service | 2031-12-01

-- T2: Pruefer leer -> 1
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'   ', @WallThicknessMm = 5.50, @Message = @msg OUTPUT;
SELECT 'T2' AS Test, @rc AS Rc, @msg AS Msg;

-- T3: Segment unbekannt -> 2
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'999-XX-999', @Seq = 1,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 5.50, @Message = @msg OUTPUT;
SELECT 'T3' AS Test, @rc AS Rc, @msg AS Msg;

-- T4: Datum in der Zukunft -> 3
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 5.50,
     @InspectionDate = '20991231', @Message = @msg OUTPUT;
SELECT 'T4' AS Test, @rc AS Rc, @msg AS Msg;

-- T5: Tippfehler 55.0 statt 5.50 -> 4
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 55.0, @Message = @msg OUTPUT;
SELECT 'T5' AS Test, @rc AS Rc, @msg AS Msg;

-- T6: doppelt (existiert in Beispieldaten) -> 5
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-001', @Seq = 1,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 7.90,
     @InspectionDate = '20240315', @Message = @msg OUTPUT;
SELECT 'T6' AS Test, @rc AS Rc, @msg AS Msg;

-- T7: Below Minimum (4.00 < 4.72) -> 0, Leitung Blocked
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 1,
     @Inspector = N'Katrin Weber', @WallThicknessMm = 4.00,
     @InspectionDate = '20261202', @Message = @msg OUTPUT;
SELECT 'T7' AS Test, @rc AS Rc, @msg AS Msg;
SELECT 'nach T7' AS Test, LineNumber, Status, NextInspection
FROM dbo.Line WHERE LineNumber = N'100-CW-002';            -- Blocked | 2031-12-02

-- T8: alte Pruefung nachgetragen -> 0, NextInspection bleibt (juengste zaehlt)
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-003', @Seq = 1,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 6.50,
     @InspectionDate = '20240115', @Message = @msg OUTPUT;
SELECT 'T8' AS Test, @rc AS Rc, @msg AS Msg;
SELECT 'nach T8' AS Test, LineNumber, Status, NextInspection
FROM dbo.Line WHERE LineNumber = N'100-CW-003';            -- In Service | 2030-06-20

SELECT COUNT(*) AS Anzahl_im_Test FROM dbo.Inspection;     -- 8 (5 + T1 + T7 + T8)

ROLLBACK TRANSACTION;
GO

-- Nach dem ROLLBACK: alles wie vorher?
SELECT COUNT(*) AS Anzahl_danach FROM dbo.Inspection;      -- 5
SELECT 'danach' AS Test, LineNumber, Status, NextInspection
FROM dbo.Line WHERE LineNumber IN (N'100-CW-002', N'100-CW-003');
-- 100-CW-002 In Service 2030-06-20 | 100-CW-003 In Service 2030-06-20
SELECT @@TRANCOUNT AS OffeneTransaktionen;                 -- 0
GO

/* ---------------- Teil 2: Konsistenz der Beispieldaten ----------------
   Kein Prozeduraufruf: prueft, ob die fest eingetragenen Werte
   in 04 der Regel von Funktion/Prozedur folgen.
   ---------------------------------------------------------------------- */
-- Result (04, Abschnitt 14) = sfInspectionResult?             -> Stored = Computed (5 Zeilen)
SELECT i.SegmentId, i.WallThicknessMm, i.Result AS Stored,
       dbo.sfInspectionResult(i.SegmentId, i.WallThicknessMm) AS Computed
FROM dbo.Inspection AS i;

-- NextInspection (04, Abschnitt 7) = Regel uspInspectionAdd?  -> Stored = Computed (5 Zeilen)
SELECT  l.LineNumber,
        l.NextInspection AS Stored,
        DATEADD(MONTH,
            (SELECT MIN(pc.InspectionIntervalMonths)
             FROM dbo.Segment AS s JOIN dbo.PipeClass AS pc ON pc.PipeClassId = s.PipeClassId
             WHERE s.LineId = l.LineId),
            (SELECT MAX(i.InspectionDate)
             FROM dbo.Inspection AS i JOIN dbo.Segment AS s ON s.SegmentId = i.SegmentId
             WHERE s.LineId = l.LineId)) AS Computed
FROM dbo.Line AS l
ORDER BY l.LineNumber;
GO