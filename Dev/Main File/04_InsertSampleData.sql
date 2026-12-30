/* =============================================================================
   Projekt     : PipingHydraulics
   Skript      : 04_InsertSampleData.sql
   Autor       : Mohammad Amanpour
   Erstellt am : 2026-12-14
   Beschreibung: Fiktive Beispieldaten (keine realen Anlagen) fuer zwei Anlagenteile:
                   U-100 Kuehlwasserkreislauf (Wasser)
                   U-200 Dieselverladung     (Diesel)
                 Fremdschluessel werden ueber Klartext (Tag, Code, LineNumber, Name)
                 nachgeschlagen - keine fest codierten IDs.
                 CalcResult: 4 Beispielwerte (Abschnitt 15).
   Quellen     : Rohrabmessungen  ASME B36.10M / B36.19M (oeffentliche Tabellen)
                 Wasser           IAPWS-Werte (gerundet)
                 Diesel           SCHAETZWERTE im Rahmen EN 590
                 K-Werte          Richtwerte, turbulente Stroemung, voll geoeffnet
                 Alle Werte vor produktiver Nutzung gegen eigene Quellen pruefen!
   Ausfuehrung : nach 03_CreateDependentTables.sql
   ============================================================================= */

USE PipingHydraulics;
GO

/* ---------------------------------------------------------------------------
   1) Anlagenteile
   --------------------------------------------------------------------------- */
INSERT INTO dbo.PlantUnit (Code, Name) VALUES
    (N'U-100', N'Cooling Water Circuit'),
    (N'U-200', N'Diesel Loading');
GO

/* ---------------------------------------------------------------------------
   2) Medien (Stoffwerte stehen je Betriebsfall in OperatingCase)
   --------------------------------------------------------------------------- */
INSERT INTO dbo.Fluid (FluidCode, Name, Phase) VALUES
    (N'W',   N'Water',       N'L'),
    (N'DSL', N'Diesel Fuel', N'L');
GO

/* ---------------------------------------------------------------------------
   3) Rohrklassen
   --------------------------------------------------------------------------- */
INSERT INTO dbo.PipeClass
    (Code, MaterialName, MaterialStandard, RoughnessMm, RatingPn, TminC, TmaxC,
     CorrosionAllowanceMm, InspectionIntervalMonths)
VALUES
    (N'A1B', N'P265GH',        N'EN 10216-2', 0.0450, 16, -10, 300, 1.5,  60),  -- C-Stahl, Wasser
    (N'A2B', N'P265GH',        N'EN 10216-2', 0.0450, 40, -10, 300, 3.0,  36),  -- C-Stahl, Kohlenwasserstoffe
    (N'S1A', N'1.4404 (316L)', N'EN 10216-5', 0.0150, 16, -50, 400, 0.0, 120);  -- Edelstahl
GO

/* ---------------------------------------------------------------------------
   4) Rohrabmessungen (ASME B36.10M / B36.19M)
      Nps mit Leerzeichen wie in hydraulics.py: '1 1/2'
      ScheduleAlias: STD = Sch 40 bis NPS 10, XS = Sch 80 bis NPS 8
   --------------------------------------------------------------------------- */
INSERT INTO dbo.PipeSize (Nps, Schedule, ScheduleAlias, Dn, OuterDiameterMm, WallThicknessMm) VALUES
    (N'1',     N'40',  N'STD',  25,  33.40,  3.38),
    (N'1',     N'80',  N'XS',   25,  33.40,  4.55),
    (N'1 1/2', N'40',  N'STD',  40,  48.30,  3.68),
    (N'1 1/2', N'80',  N'XS',   40,  48.30,  5.08),
    (N'2',     N'40',  N'STD',  50,  60.30,  3.91),
    (N'2',     N'80',  N'XS',   50,  60.30,  5.54),
    (N'2',     N'10S', NULL,    50,  60.30,  2.77),
    (N'3',     N'40',  N'STD',  80,  88.90,  5.49),
    (N'3',     N'80',  N'XS',   80,  88.90,  7.62),
    (N'3',     N'10S', NULL,    80,  88.90,  3.05),
    (N'4',     N'40',  N'STD', 100, 114.30,  6.02),
    (N'4',     N'80',  N'XS',  100, 114.30,  8.56),
    (N'4',     N'10S', NULL,   100, 114.30,  3.05),
    (N'6',     N'40',  N'STD', 150, 168.30,  7.11),
    (N'6',     N'80',  N'XS',  150, 168.30, 10.97),
    (N'8',     N'40',  N'STD', 200, 219.10,  8.18),
    (N'8',     N'80',  N'XS',  200, 219.10, 12.70),
    (N'10',    N'40',  N'STD', 250, 273.10,  9.27),   -- 10": XS ist NICHT Sch 80
    (N'12',    N'STD', NULL,   300, 323.90,  9.53);   -- 12": STD ist NICHT Sch 40
GO

/* ---------------------------------------------------------------------------
   5) Komponententypen
      Formstueck-Namen muessen den Schluesseln in FITTING_K (Python) entsprechen!
   --------------------------------------------------------------------------- */
INSERT INTO dbo.ComponentType (Name, Category, DefaultK) VALUES
    -- Ausruestung
    (N'Centrifugal Pump',     N'Equipment', NULL),
    (N'Storage Tank',         N'Equipment', NULL),
    (N'Cooling Tower Basin',  N'Equipment', NULL),
    (N'Plate Heat Exchanger', N'Equipment', NULL),
    (N'Loading Arm',          N'Equipment', NULL),
        -- Armaturen (Namen und K-Werte = FITTING_K in hydraulics.py)
    (N'Gate',                 N'Valve',     0.15),
    (N'Globe',                N'Valve',     10.0),
    (N'Ball Full Bore',       N'Valve',     0.05),
    (N'Butterfly',            N'Valve',     0.40),
    (N'Swing Check',          N'Valve',     2.00),
    -- Formstuecke
    (N'90 LR',                N'Fitting',   0.30),
    (N'90 SR',                N'Fitting',   0.40),
    (N'45',                   N'Fitting',   0.20),
    (N'Tee Run',              N'Fitting',   0.20),
    (N'Tee Branch',           N'Fitting',   1.00),
    (N'Pipe Entrance',        N'Fitting',   0.50),   -- noch nicht in FITTING_K
    (N'Pipe Exit',            N'Fitting',   1.00);   -- noch nicht in FITTING_K
GO

/* ---------------------------------------------------------------------------
   6) Ausruestung - Category wird per Standardwert 'Equipment' gesetzt
      zuerst Hauptgeraete, dann Reservepumpen (Selbstbezug SpareForId)
   --------------------------------------------------------------------------- */
INSERT INTO dbo.Equipment (Tag, ComponentTypeId, PlantUnitId, DesignPressureBar, DesignTempC)
SELECT v.Tag, ct.ComponentTypeId, pu.PlantUnitId, v.Dp, v.Dt
FROM (VALUES
        (N'T-101',  N'Cooling Tower Basin',  N'U-100',  1.0, 60),
        (N'P-101A', N'Centrifugal Pump',     N'U-100', 10.0, 60),
        (N'E-101',  N'Plate Heat Exchanger', N'U-100', 10.0, 90),
        (N'T-201',  N'Storage Tank',         N'U-200',  1.0, 50),
        (N'P-201A', N'Centrifugal Pump',     N'U-200', 16.0, 50),
        (N'LA-201', N'Loading Arm',          N'U-200', 16.0, 50)
     ) AS v (Tag, TypeName, UnitCode, Dp, Dt)
JOIN dbo.ComponentType AS ct ON ct.Name = v.TypeName
JOIN dbo.PlantUnit     AS pu ON pu.Code = v.UnitCode;

INSERT INTO dbo.Equipment (Tag, ComponentTypeId, PlantUnitId, SpareForId, OperatingStatus, DesignPressureBar, DesignTempC)
SELECT v.Tag, main.ComponentTypeId, main.PlantUnitId, main.EquipmentId, N'Standby',
       main.DesignPressureBar, main.DesignTempC
FROM (VALUES (N'P-101B', N'P-101A'),
             (N'P-201B', N'P-201A')) AS v (Tag, MainTag)
JOIN dbo.Equipment AS main ON main.Tag = v.MainTag;
GO

/* ---------------------------------------------------------------------------
   7) Leitungen
      NextInspection = juengste Pruefung (Abschnitt 14) + kuerzestes Intervall
      der Rohrklassen (Abschnitt 3) - gleiche Regel wie uspInspectionAdd.
      Werte hier fest eingetragen; Pruefung per Test in 07_Procedures.sql.
   --------------------------------------------------------------------------- */
INSERT INTO dbo.Line (LineNumber, PlantUnitId, FluidCode, Service, DesignPressureBar, DesignTempC, NextInspection)
SELECT v.LineNumber, pu.PlantUnitId, v.FluidCode, v.Service, v.Dp, v.Dt, v.NextInsp
FROM (VALUES
        (N'100-CW-001',  N'U-100', N'W',   N'Pump suction from basin',      3.5, 60, '20310310'),
        (N'100-CW-002',  N'U-100', N'W',   N'Pump discharge to E-101',     10.0, 60, '20300620'),
        (N'100-CW-003',  N'U-100', N'W',   N'Return from E-101 to basin',  10.0, 90, '20300620'),
        (N'200-DSL-001', N'U-200', N'DSL', N'Tank outlet to pump suction',  3.5, 50, '20281105'),
        (N'200-DSL-002', N'U-200', N'DSL', N'Pump discharge to loading',   16.0, 50, NULL)      -- noch keine Pruefung
     ) AS v (LineNumber, UnitCode, FluidCode, Service, Dp, Dt, NextInsp)
JOIN dbo.PlantUnit AS pu ON pu.Code = v.UnitCode;
GO

/* ---------------------------------------------------------------------------
   8) Betriebsfaelle mit Stoffwerten beim jeweiligen Zustand
      Wasser: IAPWS (gerundet) | Diesel: Schaetzwerte
      Spalten: Durchfluss m³/h, T °C, p bar(a), Dichte kg/m³, kin. Viskositaet cSt
   --------------------------------------------------------------------------- */
INSERT INTO dbo.OperatingCase (LineId, CaseName, FlowM3h, TempC, PressureBar, DensityKgM3, ViscosityCst)
SELECT l.LineId, v.CaseName, v.Flow, v.T, v.P, v.Rho, v.Nu
FROM (VALUES
        (N'100-CW-001',  N'Normal', 120.0, 30, 1.3, 995.65, 0.8008),
        (N'100-CW-001',  N'Max',    145.0, 35, 1.3, 994.03, 0.7234),
        (N'100-CW-002',  N'Normal', 120.0, 30, 5.5, 995.65, 0.8008),
        (N'100-CW-002',  N'Max',    145.0, 35, 5.2, 994.03, 0.7234),
        (N'100-CW-003',  N'Normal', 120.0, 45, 3.0, 990.21, 0.6017),
        (N'100-CW-003',  N'Max',    145.0, 50, 2.8, 988.03, 0.5531),
        (N'200-DSL-001', N'Normal',  40.0, 20, 1.2, 831.50, 3.9000),
        (N'200-DSL-001', N'Min',     20.0, 10, 1.2, 838.50, 4.6000),
        (N'200-DSL-002', N'Normal',  40.0, 20, 6.0, 831.50, 3.9000),
        (N'200-DSL-002', N'Design',  50.0, 40, 7.5, 817.50, 2.8000)
     ) AS v (LineNumber, CaseName, Flow, T, P, Rho, Nu)
JOIN dbo.Line AS l ON l.LineNumber = v.LineNumber;
GO

/* ---------------------------------------------------------------------------
   9) Leitungsanschluesse (m:n Line <-> Equipment)
   --------------------------------------------------------------------------- */
INSERT INTO dbo.LineConnection (LineId, EquipmentId, Direction, Nozzle)
SELECT l.LineId, e.EquipmentId, v.Direction, v.Nozzle
FROM (VALUES
        (N'100-CW-001',  N'T-101',  N'From', N'N1'),
        (N'100-CW-001',  N'P-101A', N'To',   N'S'),
        (N'100-CW-002',  N'P-101A', N'From', N'D'),
        (N'100-CW-002',  N'E-101',  N'To',   N'N1'),
        (N'100-CW-003',  N'E-101',  N'From', N'N2'),
        (N'100-CW-003',  N'T-101',  N'To',   N'N2'),
        (N'200-DSL-001', N'T-201',  N'From', N'N3'),
        (N'200-DSL-001', N'P-201A', N'To',   N'S'),
        (N'200-DSL-002', N'P-201A', N'From', N'D'),
        (N'200-DSL-002', N'LA-201', N'To',   N'N1')
     ) AS v (LineNumber, Tag, Direction, Nozzle)
JOIN dbo.Line      AS l ON l.LineNumber = v.LineNumber
JOIN dbo.Equipment AS e ON e.Tag        = v.Tag;
GO

/* ---------------------------------------------------------------------------
   10) Segmente (Laenge m, Hoehenaenderung m, Reduzierwinkel °)
   --------------------------------------------------------------------------- */
INSERT INTO dbo.Segment (LineId, Seq, Name, Nps, Schedule, PipeClassId, LengthM, DzM, ReducerAngleDeg)
SELECT l.LineId, v.Seq, v.Name, v.Nps, v.Sch, pc.PipeClassId, v.L, v.Dz, v.Angle
FROM (VALUES
        (N'100-CW-001',  1, N'Basin outlet',   N'8', N'40', N'A1B',  12.0, -1.5, NULL),
        (N'100-CW-001',  2, N'Pump suction',   N'8', N'40', N'A1B',   3.0,  0.0, NULL),
        (N'100-CW-002',  1, N'Discharge',      N'6', N'40', N'A1B',  45.0,  6.0, NULL),
        (N'100-CW-002',  2, N'Rack to E-101',  N'6', N'40', N'A1B',  80.0,  0.0, NULL),
        (N'100-CW-003',  1, N'E-101 outlet',   N'6', N'40', N'A1B',  70.0, -2.0, NULL),
        (N'100-CW-003',  2, N'Basin return',   N'8', N'40', N'A1B',  25.0, -2.5, NULL),  -- Erweiterung: Winkel leer -> Python-Annahme
        (N'200-DSL-001', 1, N'Tank outlet',    N'4', N'40', N'A2B',  18.0, -0.5, NULL),
        (N'200-DSL-002', 1, N'Discharge',      N'4', N'40', N'A2B',  30.0,  3.0, NULL),
        (N'200-DSL-002', 2, N'Loading header', N'4', N'40', N'A2B', 120.0,  0.0, NULL)
     ) AS v (LineNumber, Seq, Name, Nps, Sch, ClassCode, L, Dz, Angle)
JOIN dbo.Line      AS l  ON l.LineNumber = v.LineNumber
JOIN dbo.PipeClass AS pc ON pc.Code      = v.ClassCode;
GO

/* ---------------------------------------------------------------------------
   11) Formstuecke je Segment - Category per Standardwert 'Fitting'
   --------------------------------------------------------------------------- */
INSERT INTO dbo.SegmentFitting (SegmentId, ComponentTypeId, Quantity)
SELECT s.SegmentId, ct.ComponentTypeId, v.Qty
FROM (VALUES
        (N'100-CW-001',  1, N'Pipe Entrance', 1),
        (N'100-CW-001',  1, N'90 LR',         2),
        (N'100-CW-002',  1, N'90 LR',         4),
        (N'100-CW-002',  2, N'90 LR',         3),
        (N'100-CW-002',  2, N'Tee Run',       2),
        (N'100-CW-003',  1, N'90 LR',         3),
        (N'100-CW-003',  2, N'90 LR',         2),
        (N'100-CW-003',  2, N'Pipe Exit',     1),
        (N'200-DSL-001', 1, N'Pipe Entrance', 1),
        (N'200-DSL-001', 1, N'90 SR',        2),
        (N'200-DSL-002', 1, N'90 LR',         3),
        (N'200-DSL-002', 2, N'90 LR',         5),
        (N'200-DSL-002', 2, N'Tee Branch',    1)
     ) AS v (LineNumber, Seq, TypeName, Qty)
JOIN dbo.Line          AS l  ON l.LineNumber = v.LineNumber
JOIN dbo.Segment       AS s  ON s.LineId = l.LineId AND s.Seq = v.Seq
JOIN dbo.ComponentType AS ct ON ct.Name  = v.TypeName;
GO

/* ---------------------------------------------------------------------------
   12) Zusatzverluste je Segment (genau EINER von DpBar / ExtraK, je Stueck)
   --------------------------------------------------------------------------- */
INSERT INTO dbo.SegmentExtraLoss (SegmentId, Name, Quantity, Category, DpBar, ExtraK)
SELECT s.SegmentId, v.Name, v.Qty, v.Cat, v.Dp, v.K
FROM (VALUES
        (N'100-CW-001',  2, N'Suction strainer', 1, N'Strainer',  NULL, 2.00),
        (N'100-CW-002',  2, N'FE-1001 orifice',  1, N'Orifice',   0.250, NULL),
        (N'200-DSL-002', 2, N'FT-2001 meter',    1, N'Flowmeter', 0.300, NULL)
     ) AS v (LineNumber, Seq, Name, Qty, Cat, Dp, K)
JOIN dbo.Line    AS l ON l.LineNumber = v.LineNumber
JOIN dbo.Segment AS s ON s.LineId = l.LineId AND s.Seq = v.Seq;
GO

/* ---------------------------------------------------------------------------
   13) Armaturen - Category per Standardwert 'Valve'
       Drei Varianten fuer Regelventile (siehe Python):
         FV-1004: Kvs + Kennlinie       -> Kv aus Oeffnung berechnen
         FV-2004: Datenblatt-Dp          -> Dp direkt verwenden
         FV-2005: weder Kvs noch Dp      -> Faustregel in Python
   --------------------------------------------------------------------------- */
INSERT INTO dbo.Valve
    (Tag, SegmentId, ComponentTypeId, OpeningPct, IsControlValve, Characteristic, Kvs, DatasheetDpBar,
     Actuator, NormalPosition, SafetyRelevant)
SELECT v.Tag, s.SegmentId, ct.ComponentTypeId, v.Opening, v.IsCv, v.Charac, v.Kvs, v.Dp,
       v.Actuator, v.Pos, v.Safety
FROM (VALUES
        (N'HV-1001', N'100-CW-001',  2, N'Gate',        100.0, 0, NULL,                 NULL,  NULL,  N'Manual',    N'LO', 0),
        (N'HV-1002', N'100-CW-002',  1, N'Swing Check', 100.0, 0, NULL,                 NULL,  NULL,  N'Manual',    N'NO', 0),
        (N'HV-1003', N'100-CW-002',  1, N'Gate',        100.0, 0, NULL,                 NULL,  NULL,  N'Manual',    N'NO', 0),
        (N'FV-1004', N'100-CW-002',  2, N'Globe',        75.0, 1, N'Equal-Percentage', 400.0, NULL,  N'Pneumatic', N'NO', 0),
        (N'HV-1005', N'100-CW-003',  2, N'Butterfly',   100.0, 0, NULL,                 NULL,  NULL,  N'Manual',    N'NO', 0),
        (N'XV-2001', N'200-DSL-001', 1, N'Ball Full Bore',        100.0, 0, NULL,                 NULL,  NULL,  N'Pneumatic', N'NC', 1),  -- Tankabsperrung
        (N'HV-2002', N'200-DSL-002', 1, N'Swing Check', 100.0, 0, NULL,                 NULL,  NULL,  N'Manual',    N'NO', 0),
        (N'HV-2003', N'200-DSL-002', 2, N'Ball Full Bore',        100.0, 0, NULL,                 NULL,  NULL,  N'Manual',    N'NO', 0),
        (N'FV-2004', N'200-DSL-002', 2, N'Globe',        60.0, 1, NULL,                 NULL,  0.800, N'Electric',  N'NO', 0),
        (N'FV-2005', N'200-DSL-002', 2, N'Globe',       100.0, 1, NULL,                 NULL,  NULL,  N'Pneumatic', N'NC', 0)
     ) AS v (Tag, LineNumber, Seq, TypeName, Opening, IsCv, Charac, Kvs, Dp, Actuator, Pos, Safety)
JOIN dbo.Line          AS l  ON l.LineNumber = v.LineNumber
JOIN dbo.Segment       AS s  ON s.LineId = l.LineId AND s.Seq = v.Seq
JOIN dbo.ComponentType AS ct ON ct.Name  = v.TypeName;
GO

/* ---------------------------------------------------------------------------
   14) Inspektionen (Wanddickenmessungen, Vergangenheit; fiktive Pruefer)
       Result nach Regel der Funktion sfInspectionResult (vereinfacht):
         t >= 0,875 * Nennwand        -> OK
         t >= 0,875 * Nennwand - CA   -> Warning
         sonst                        -> Below Minimum
       Werte hier fest eingetragen, da 04 VOR 06_Functions.sql laeuft.
   --------------------------------------------------------------------------- */
INSERT INTO dbo.Inspection (Inspector, SegmentId, InspectionDate, WallThicknessMm, Result)
SELECT v.Inspector, s.SegmentId, v.D, v.Wall, v.Res
FROM (VALUES
        (N'100-CW-001',  1, N'Thomas Schulz', CAST('20240315' AS DATE), 7.95, N'OK'),
        (N'100-CW-001',  1, N'Thomas Schulz', CAST('20260310' AS DATE), 7.60, N'OK'),
        (N'100-CW-002',  1, N'Katrin Weber',  CAST('20250620' AS DATE), 6.85, N'OK'),
        (N'100-CW-003',  1, N'Katrin Weber',  CAST('20250620' AS DATE), 5.10, N'Warning'),   -- deutlicher Wandabtrag
        (N'200-DSL-001', 1, N'Thomas Schulz', CAST('20251105' AS DATE), 5.90, N'OK')
     ) AS v (LineNumber, Seq, Inspector, D, Wall, Res)
JOIN dbo.Line    AS l ON l.LineNumber = v.LineNumber
JOIN dbo.Segment AS s ON s.LineId = l.LineId AND s.Seq = v.Seq;
GO

/* ---------------------------------------------------------------------------
   15) Berechnungsergebnisse - Beispiel fuer Leitung 100-CW-002
       erzeugt mit run_calc.py / hydraulics.py (Repository pipe-pressure-loss),
       2026-12-30. Bei Aenderung der Eingaben oben MUESSEN diese Werte
       neu berechnet werden (run_calc.py ausfuehren und hier uebernehmen).
   --------------------------------------------------------------------------- */
INSERT INTO dbo.CalcResult (SegmentId, OperatingCaseId, LineId, VelocityMs, Reynolds,
                            FrictionFactor, HPipeM, HFitM, HValveM, HReducerM, HExtraM, HStaticM)
SELECT s.SegmentId, oc.OperatingCaseId, l.LineId,
       v.Vel, v.Re, v.F, v.HPipe, v.HFit, v.HValve, v.HRed, v.HExtra, v.HStat
FROM (VALUES
        (N'100-CW-002', 1, N'Normal', 1.788, 343968.4, 0.016796, 0.799, 0.195, 0.350, 0.000, 0.000, 6.000),
        (N'100-CW-002', 2, N'Normal', 1.788, 343968.4, 0.016796, 1.420, 0.212, 6.487, 0.000, 2.560, 0.000),
        (N'100-CW-002', 1, N'Max',    2.160, 460098.5, 0.016407, 1.140, 0.285, 0.511, 0.000, 0.000, 6.000),
        (N'100-CW-002', 2, N'Max',    2.160, 460098.5, 0.016407, 2.026, 0.309, 9.472, 0.000, 2.564, 0.000)
     ) AS v (LineNumber, Seq, CaseName, Vel, Re, F, HPipe, HFit, HValve, HRed, HExtra, HStat)
JOIN dbo.Line          AS l  ON l.LineNumber = v.LineNumber
JOIN dbo.Segment       AS s  ON s.LineId = l.LineId AND s.Seq = v.Seq
JOIN dbo.OperatingCase AS oc ON oc.LineId = l.LineId AND oc.CaseName = v.CaseName;
GO

/* ---------------------------------------------------------------------------
   Kontrolle: Anzahl Datensaetze je Tabelle (CalcResult = 4 erwartet)
   --------------------------------------------------------------------------- */
SELECT t.name AS Tabelle, SUM(p.rows) AS Datensaetze
FROM sys.tables AS t
JOIN sys.partitions AS p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
WHERE t.is_ms_shipped = 0
GROUP BY t.name
ORDER BY t.name;
GO
