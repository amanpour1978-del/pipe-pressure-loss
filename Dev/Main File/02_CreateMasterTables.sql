/* =============================================================================
   Projekt     : PipingHydraulics
   Skript      : 02_CreateMasterTables.sql
   Autor       : Mohammad Amanpour
   Erstellt am : 2026-12-11
   Beschreibung: Stamm- und Kopftabellen (alles, was nicht von Segment abhaengt).
                 Reihenfolge: zuerst Tabellen ohne Fremdschluessel, dann abhaengige.
                 Tabellen: PlantUnit, Fluid, PipeClass, PipeSize,
                           ComponentType, Equipment, Line, OperatingCase,
                           LineConnection, Segment
   Ausfuehrung : nach 01_CreateDatabase.sql
   ============================================================================= */

USE PipingHydraulics;
GO

/* -----------------------------------------------------------------------------
   PlantUnit - Anlagenteile (z. B. U-100 Kuehlwasser)
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.PlantUnit
(
    PlantUnitId  INT           NOT NULL IDENTITY(1,1),
    Code         NVARCHAR(10)  NOT NULL,          -- Kurzzeichen, z. B. 'U-100'
    Name         NVARCHAR(100) NOT NULL,
    CONSTRAINT pkPlantUnit     PRIMARY KEY (PlantUnitId),
    CONSTRAINT uqPlantUnitCode UNIQUE (Code)
);
GO

/* -----------------------------------------------------------------------------
   Fluid - Medien (Stammdaten ohne Zustandsgroessen)
   Stoffwerte (Dichte, Viskositaet) stehen je Betriebsfall in OperatingCase
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.Fluid
(
    FluidCode    NVARCHAR(10)  NOT NULL,          -- z. B. 'W' (Wasser), 'DSL' (Diesel)
    Name         NVARCHAR(100) NOT NULL,
    Phase        NVARCHAR(2)   NOT NULL CONSTRAINT dfFluidPhase DEFAULT N'L',
    CONSTRAINT pkFluid      PRIMARY KEY (FluidCode),
    CONSTRAINT ckFluidPhase CHECK (Phase IN (N'L', N'G', N'2P'))   -- fluessig, gasfoermig, zweiphasig
);
GO

/* -----------------------------------------------------------------------------
   PipeClass - Rohrklassen inkl. Werkstoff und Rauheit
   Bewusste Entscheidung: Werkstoff hier statt in eigener Tabelle (max. 15 Tabellen).
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.PipeClass
(
    PipeClassId              INT           NOT NULL IDENTITY(1,1),
    Code                     NVARCHAR(10)  NOT NULL,     -- z. B. 'A1B'
    MaterialName             NVARCHAR(50)  NOT NULL,     -- z. B. 'P265GH'
    MaterialStandard         NVARCHAR(50)  NULL,         -- z. B. 'EN 10216-2'
    RoughnessMm              DECIMAL(6,4)  NOT NULL,     -- absolute Rauheit in mm
    RatingPn                 SMALLINT      NOT NULL,     -- Nenndruck PN
    TminC                    DECIMAL(6,1)  NOT NULL,
    TmaxC                    DECIMAL(6,1)  NOT NULL,
    CorrosionAllowanceMm     DECIMAL(4,2)  NOT NULL CONSTRAINT dfPipeClassCa       DEFAULT 0,
    InspectionIntervalMonths SMALLINT      NOT NULL CONSTRAINT dfPipeClassInterval DEFAULT 60,
    CONSTRAINT pkPipeClass          PRIMARY KEY (PipeClassId),
    CONSTRAINT uqPipeClassCode      UNIQUE (Code),
    CONSTRAINT ckPipeClassRoughness CHECK (RoughnessMm > 0),
    CONSTRAINT ckPipeClassRating    CHECK (RatingPn > 0),
    CONSTRAINT ckPipeClassTemp      CHECK (TminC < TmaxC),
    CONSTRAINT ckPipeClassCa        CHECK (CorrosionAllowanceMm >= 0),
    CONSTRAINT ckPipeClassInterval  CHECK (InspectionIntervalMonths BETWEEN 1 AND 240)
);
GO

/* -----------------------------------------------------------------------------
   PipeSize - Rohrabmessungen nach NPS und Schedule (ASME B36.10/B36.19)
   Innendurchmesser = OuterDiameterMm - 2 * WallThicknessMm
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.PipeSize
(
    Nps           NVARCHAR(10) NOT NULL,          -- z. B. '4', '1 1/2'
    Schedule        NVARCHAR(10) NOT NULL,          -- z. B. '40', '80' '10S'
    ScheduleAlias       NVARCHAR(10) NULL,                -- z. B. 'STD', 'XS'
    Dn               SMALLINT     NOT NULL,          -- zugehoerige Nennweite DN
    OuterDiameterMm  DECIMAL(7,2) NOT NULL,
    WallThicknessMm  DECIMAL(6,2) NOT NULL,
    
    CONSTRAINT pkPipeSize        PRIMARY KEY (Nps, Schedule),
    CONSTRAINT ckPipeSizeDn      CHECK (Dn > 0),
    CONSTRAINT ckPipeSizeOd       CHECK (OuterDiameterMm > 0),
    CONSTRAINT ckPipeSizeWall   CHECK (WallThicknessMm > 0 AND 2 * WallThicknessMm < OuterDiameterMm),
    CONSTRAINT ckPipeSizeScheduleAlias    CHECK (ScheduleAlias IN (N'STD', N'XS', N'XXS')),
    CONSTRAINT ckPipeSizeNpsFormat CHECK (Nps NOT LIKE N'%-%')   -- '1 1/2' statt '1-1/2'
);
GO

CREATE UNIQUE NONCLUSTERED INDEX uxPipeSizeAlias
    ON dbo.PipeSize (Nps, ScheduleAlias)
    WHERE ScheduleAlias IS NOT NULL;

GO
/* -----------------------------------------------------------------------------
   ComponentType - gemeinsamer Typkatalog fuer Ausruestung, Armaturen, Formstuecke
   Name entspricht bei Formstuecken den Schluesseln in FITTING_K (Python)
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.ComponentType
(
    ComponentTypeId  INT           NOT NULL IDENTITY(1,1),
    Name             NVARCHAR(50)  NOT NULL,         -- z. B. 'Centrifugal Pump', 'Globe', '90 LR'
    Category         NVARCHAR(20)  NOT NULL,
    DefaultK         DECIMAL(8,4)  NULL,             -- Widerstandsbeiwert (nur Armaturen/Formstuecke)
    CONSTRAINT pkComponentType         PRIMARY KEY (ComponentTypeId),
    CONSTRAINT uqComponentTypeName     UNIQUE (Name),
    CONSTRAINT uqComponentTypeIdCategory     UNIQUE (ComponentTypeId, Category),
    CONSTRAINT ckComponentTypeCategory   CHECK (Category IN (N'Equipment', N'Valve', N'Fitting')),
    CONSTRAINT ckComponentTypeK         CHECK (DefaultK IS NULL OR DefaultK >= 0)
);
GO

/* -----------------------------------------------------------------------------
   Equipment - Ausruestung (Pumpen, Behaelter, Waermeuebertrager ...)
   SpareForId: Selbstbezug, Reservepumpe -> Hauptpumpe (P-101B -> P-101A)
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.Equipment
(
    EquipmentId        INT           NOT NULL IDENTITY(1,1),
    Tag                NVARCHAR(20)  NOT NULL,       -- z. B. 'P-101A'
    ComponentTypeId    INT           NOT NULL,
    PlantUnitId        INT           NOT NULL,
    Category            NVARCHAR(20) NOT NULL CONSTRAINT dfEquipmentCategory DEFAULT N'Equipment',
    SpareForId         INT           NULL,
    OperatingStatus    NVARCHAR(20)  NOT NULL CONSTRAINT dfEquipmentStatus DEFAULT N'Running',
    DesignPressureBar  DECIMAL(8,2)  NULL,
    DesignTempC        DECIMAL(6,1)  NULL,
    CONSTRAINT pkEquipment              PRIMARY KEY (EquipmentId),
    CONSTRAINT uqEquipmentTag            UNIQUE (Tag),
    CONSTRAINT fkEquipmentComponentType  FOREIGN KEY (ComponentTypeId, Category) REFERENCES dbo.ComponentType (ComponentTypeId, Category),
    CONSTRAINT fkEquipmentPlantUnit       FOREIGN KEY (PlantUnitId)     REFERENCES dbo.PlantUnit (PlantUnitId),
    CONSTRAINT fkEquipmentSpareFor        FOREIGN KEY (SpareForId)      REFERENCES dbo.Equipment (EquipmentId),
    CONSTRAINT ckEquipmentStatus          CHECK (OperatingStatus IN (N'Running', N'Standby', N'Maintenance', N'Out of Service')),
    CONSTRAINT ckEquipmentNotSelfSpare      CHECK (SpareForId IS NULL OR SpareForId <> EquipmentId),
    CONSTRAINT ckEquipmentCategory CHECK (Category = N'Equipment')
);
GO

CREATE NONCLUSTERED INDEX ixEquipmentPlantUnit     ON dbo.Equipment (PlantUnitId);
CREATE NONCLUSTERED INDEX ixEquipmentComponentType ON dbo.Equipment (ComponentTypeId);
GO

/* -----------------------------------------------------------------------------
   Line - Leitungen (Kopfdaten der Line List)
   Hinweis: 'LINENO' ist in T-SQL ein reserviertes Wort -> Spalte heisst LineNumber
   Betriebszustaende (Durchfluss, T, p) stehen in OperatingCase
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.Line
(
    LineId             INT           NOT NULL IDENTITY(1,1),
    LineNumber         NVARCHAR(30)  NOT NULL,       -- z. B. '100-P-001'
    PlantUnitId        INT           NOT NULL,
    FluidCode          NVARCHAR(10)  NOT NULL,
    Service            NVARCHAR(100) NULL,           -- Kurzbeschreibung
    DesignPressureBar  DECIMAL(8,2)  NULL,
    DesignTempC        DECIMAL(6,1)  NULL,
    Status             NVARCHAR(20)  NOT NULL CONSTRAINT dfLineStatus DEFAULT N'In Service',      -- 'Blocked' setzt uspInspectionAdd bei 'Below Minimum'; Entsperren manuell
    NextInspection     DATE          NULL,           -- von uspInspectionAdd gesetzt (juengste Pruefung + kuerzestes Intervall)
    CONSTRAINT pkLine          PRIMARY KEY (LineId),
    CONSTRAINT uqLineNumber    UNIQUE (LineNumber),
    CONSTRAINT fkLinePlantUnit FOREIGN KEY (PlantUnitId) REFERENCES dbo.PlantUnit (PlantUnitId),
    CONSTRAINT fkLineFluid     FOREIGN KEY (FluidCode)   REFERENCES dbo.Fluid (FluidCode),
    CONSTRAINT ckLineStatus    CHECK (Status IN (N'Planned', N'In Service', N'Blocked', N'Decommissioned'))
);
GO

CREATE NONCLUSTERED INDEX ixLinePlantUnit ON dbo.Line (PlantUnitId);
CREATE NONCLUSTERED INDEX ixLineFluid     ON dbo.Line (FluidCode);
GO

/* -----------------------------------------------------------------------------
   OperatingCase - Betriebsfaelle je Leitung (Min / Normal / Max / Design)
   Dynamische Daten: Grundlage fuer die Hydraulikberechnung in Python
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.OperatingCase
(
    OperatingCaseId  INT           NOT NULL IDENTITY(1,1),
    LineId           INT           NOT NULL,
    CaseName         NVARCHAR(10)  NOT NULL,
    FlowM3h         DECIMAL(10,3) NOT NULL,         -- Volumenstrom in m³/h
    TempC              DECIMAL(6,1)  NOT NULL,         -- Betriebstemperatur C° an Leitung
    PressureBar      DECIMAL(8,3)  NOT NULL,         -- Betriebsdruck bar(a) am Leitungsanfang
    DensityKgM3        DECIMAL (10,4) NOT NULL,         -- BetriebsDensity KgM3 an Leitung
    ViscosityCst        DECIMAL (10,4) NOT NULL,         -- BetriebsViscosity Cst an Leitung
    CONSTRAINT pkOperatingCase      PRIMARY KEY (OperatingCaseId),
    CONSTRAINT uqOperatingCaseNameLine      UNIQUE (LineId, CaseName),       -- deckt auch Suche nach LineId ab
    CONSTRAINT uqOperatingCaseIdLine      UNIQUE (LineId, OperatingCaseId),       -- Ziel fuer FK aus CalcResult
    CONSTRAINT fkOperatingCaseLine  FOREIGN KEY (LineId) REFERENCES dbo.Line (LineId),
    CONSTRAINT ckOperatingCaseName  CHECK (CaseName IN (N'Min', N'Normal', N'Max', N'Design')),
    CONSTRAINT ckOperatingCaseFlow  CHECK (FlowM3h > 0),
    CONSTRAINT ckOperatingCasePress CHECK (PressureBar > 0),
    CONSTRAINT ckOperatingCaseDensity CHECK (DensityKgM3 > 0),
    CONSTRAINT ckOperatingCaseViscosity CHECK (ViscosityCst > 0)


);
GO

/* -----------------------------------------------------------------------------
   LineConnection - m:n zwischen Line und Equipment
   ersetzt from_equipment / to_equipment aus dem Python-Schema
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.LineConnection
(
    LineId       INT          NOT NULL,
    EquipmentId  INT          NOT NULL,
    Direction    NVARCHAR(4)  NOT NULL,              -- 'From' = Quelle, 'To' = Ziel
    Nozzle       NVARCHAR(10) NULL,                  -- Stutzen, z. B. 'N1'
    CONSTRAINT pkLineConnection          PRIMARY KEY (LineId, EquipmentId),
    CONSTRAINT fkLineConnectionLine      FOREIGN KEY (LineId)      REFERENCES dbo.Line (LineId),
    CONSTRAINT fkLineConnectionEquipment FOREIGN KEY (EquipmentId) REFERENCES dbo.Equipment (EquipmentId),
    CONSTRAINT ckLineConnectionDirection CHECK (Direction IN (N'From', N'To'))
);
GO

CREATE NONCLUSTERED INDEX ixLineConnectionEquipment ON dbo.LineConnection (EquipmentId);
GO

/* -----------------------------------------------------------------------------
   Segment - Abschnitt einer Leitung mit gleicher Abmessung/Rohrklasse
   Uebernommen aus dem Python-Schema (Tabelle segments).
   Muss nach Line, PipeSize und PipeClass angelegt werden und vor allen
   Tabellen in 03_CreateDependentTables.sql.
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.Segment
(
    SegmentId        INT           NOT NULL IDENTITY(1,1),
    LineId           INT           NOT NULL,
    Seq              INT           NOT NULL,         -- Reihenfolge in Stroemungsrichtung: 1, 2, 3 ...
    Name             NVARCHAR(20)  NULL,             -- max. 20 Zeichen (wie im Web-Frontend)
    Nps              NVARCHAR(10)  NOT NULL,
    Schedule         NVARCHAR(10)  NOT NULL,
    PipeClassId      INT           NOT NULL,
    LengthM          DECIMAL(9,2)  NOT NULL,         -- gestreckte Laenge in m
    DzM              DECIMAL(8,2)  NOT NULL CONSTRAINT dfSegmentDzM DEFAULT 0,
                                                     -- Hoehenaenderung: + steigt, - faellt, 0 eben
    ReducerAngleDeg  DECIMAL(5,1)  NULL,             -- leer = Annahme 30° + 10 % (Python)
    CONSTRAINT pkSegment             PRIMARY KEY (SegmentId),
    CONSTRAINT uqSegmentSegIdLineId  UNIQUE (SegmentId, LineId),        -- Ziel fuer FK aus CalcResult
    CONSTRAINT fkSegmentLine         FOREIGN KEY (LineId)         REFERENCES dbo.Line (LineId)
                                     ON DELETE CASCADE,                 -- Leitung geloescht -> Segmente ebenfalls
    CONSTRAINT fkSegmentPipeSize     FOREIGN KEY (Nps, Schedule)  REFERENCES dbo.PipeSize (Nps, Schedule),
    CONSTRAINT fkSegmentPipeClass    FOREIGN KEY (PipeClassId)    REFERENCES dbo.PipeClass (PipeClassId),
    CONSTRAINT ckSegmentSeq          CHECK (Seq >= 1),
    CONSTRAINT ckSegmentLength       CHECK (LengthM > 0),
    CONSTRAINT ckSegmentDz           CHECK (ABS(DzM) <= LengthM),       -- Hoehenaenderung max. Rohrlaenge
    CONSTRAINT ckSegmentReducerAngle CHECK (ReducerAngleDeg IS NULL OR (ReducerAngleDeg > 0 AND ReducerAngleDeg <= 180)),
    CONSTRAINT ckSegmentName         CHECK (Name IS NULL OR LEN(Name) <= 20)
);
GO

-- Eindeutige Reihenfolge je Leitung; zugleich schnelle Suche "alle Segmente einer Leitung"
CREATE UNIQUE NONCLUSTERED INDEX uxSegmentLineSeq   ON dbo.Segment (LineId, Seq);
-- Suche nach Abmessung (z. B. "alle Segmente 4 inch Sch 40")
CREATE NONCLUSTERED INDEX        ixSegmentPipeSize  ON dbo.Segment (Nps, Schedule);
-- Suche nach Rohrklasse
CREATE NONCLUSTERED INDEX        ixSegmentPipeClass ON dbo.Segment (PipeClassId);
GO
