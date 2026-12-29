/* =============================================================================
   Projekt     : PipingHydraulics
   Skript      : 07_Procedures_InspectionAdd_Test_Kurz.sql
   Beschreibung: Kurztest uspInspectionAdd (Erfolg + Sperre, Eingabefehler)
   Ausfuehrung : nach 08_Triggers.sql
   ============================================================================= */
USE PipingHydraulics;
GO

SET XACT_ABORT ON;
BEGIN TRANSACTION;

DECLARE @msg NVARCHAR(400), @rc INT;

-- Test 1: gueltige Messung, Below Minimum (4.00 < 4.72)
--         -> Rc 0, Inspection gespeichert, Leitung Blocked, NextInspection 2031-12-02
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 1,
     @Inspector = N'Katrin Weber', @WallThicknessMm = 4.00,
     @InspectionDate = '20261202', @Message = @msg OUTPUT;
SELECT 'Test 1' AS Test, @rc AS Rc, @msg AS Msg;
SELECT LineNumber, Status, NextInspection
FROM dbo.Line WHERE LineNumber = N'100-CW-002';            -- Blocked | 2031-12-02

-- Test 2: Eingabefehler (Tippfehler 55.0 statt 5.50) -> Rc 4, nichts gespeichert
EXEC @rc = dbo.uspInspectionAdd @LineNumber = N'100-CW-002', @Seq = 2,
     @Inspector = N'Thomas Schulz', @WallThicknessMm = 55.0, @Message = @msg OUTPUT;
SELECT 'Test 2' AS Test, @rc AS Rc, @msg AS Msg;

SELECT COUNT(*) AS Anzahl_im_Test FROM dbo.Inspection;     -- 6 (5 + Test 1)

ROLLBACK TRANSACTION;
GO

-- Test 3: nach ROLLBACK alles wie vorher
SELECT COUNT(*) AS Anzahl_danach, @@TRANCOUNT AS OffeneTransaktionen
FROM dbo.Inspection;                                       -- 5 | 0
SELECT LineNumber, Status, NextInspection
FROM dbo.Line WHERE LineNumber = N'100-CW-002';            -- In Service | 2030-06-20
GO