USE PipingHydraulics;
GO

SET XACT_ABORT ON;      -- bei Fehler: sofort abbrechen + automatisch ROLLBACK
BEGIN TRANSACTION;


-- Test 1: alle Hauptequipments -> 6 Zeilen
SELECT * FROM dbo.vwEquipmentSpare ORDER BY MainTag;

-- Test 2: Equipment OHNE Reserve -> 4 Zeilen (E-101, LA-201, T-101, T-201)
SELECT MainTag FROM dbo.vwEquipmentSpare WHERE SpareTag IS NULL;

ROLLBACK TRANSACTION;   -- alles zurueck