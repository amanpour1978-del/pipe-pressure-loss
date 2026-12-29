USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;
SELECT * FROM dbo.tfPipeClassLength(100) ORDER BY UnitCode;  
SELECT * FROM dbo.tfPipeClassLength(200) ORDER BY UnitCode;  
SELECT * FROM dbo.tfPipeClassLength(300) ORDER BY UnitCode; 
ROLLBACK TRANSACTION;   -- alles zurueck