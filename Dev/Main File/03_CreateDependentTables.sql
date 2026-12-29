/* =============================================================================
   Projekt     : PipingHydraulics
   Skript      : 03_CreateDependentTables.sql
   Autor       : Mohammad Amanpour
   Erstellt am : 2026-12-11
   Beschreibung: Tabellen, die von Segment abhaengen:
                 SegmentFitting (m:n), SegmentExtraLoss, Valve, Inspection, CalcResult
   Ausfuehrung : nach 02_CreateMasterTables.sql
   ============================================================================= */

USE PipingHydraulics;
GO

/* -----------------------------------------------------------------------------
   SegmentFitting - m:n zwischen Segment und ComponentType
   Formstuecke OHNE eigene Kennzeichnung (Boegen, T-Stuecke ...), mit Anzahl.
   Ventile mit Tag-Nummer stehen in der Tabelle Valve.
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.SegmentFitting
(
    SegmentId        INT       NOT NULL,
    ComponentTypeId  INT       NOT NULL,
    Quantity         SMALLINT  NOT NULL CONSTRAINT dfSegmentFittingQty DEFAULT 1,
    Category     NVARCHAR(20) NOT NULL CONSTRAINT dfSegmentFittingCategory DEFAULT N'Fitting',
    CONSTRAINT pkSegmentFitting              PRIMARY KEY (SegmentId, ComponentTypeId),
    CONSTRAINT fkSegmentFittingSegment       FOREIGN KEY (SegmentId)       REFERENCES dbo.Segment (SegmentId)
                                             ON DELETE CASCADE,
    
    CONSTRAINT ckSegmentFittingQty           CHECK (Quantity >= 1),
    CONSTRAINT ckSegmentFittingCategory CHECK (Category = N'Fitting'),
    CONSTRAINT fkSegmentFittingType FOREIGN KEY (ComponentTypeId, Category) REFERENCES dbo.ComponentType (ComponentTypeId, Category)
    
);
GO


CREATE NONCLUSTERED INDEX ixSegmentFittingComponentType ON dbo.SegmentFitting (ComponentTypeId);

GO

/* -----------------------------------------------------------------------------
   SegmentExtraLoss - Zusatzverluste je Segment (Siebe, Messblenden, Durchflussmesser ...)
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.SegmentExtraLoss
(
    SegmentExtraLossId        INT  NOT NULL IDENTITY(1,1),
    SegmentId        INT       NOT NULL,
    Name              NVARCHAR(20)  NOT NULL,         -- z. B. 'FT-1101'
    Quantity         SMALLINT  NOT NULL CONSTRAINT dfSegmentExtraLossQty DEFAULT 1,       ---DpBar / ExtraK gelten PRO STUECK; Python multipliziert
    Category     NVARCHAR(20) NOT NULL CONSTRAINT dfSegmentExtraLossCategory DEFAULT N'Other',
    DpBar        Decimal(8,3),
    ExtraK        Decimal(8,3),
    CONSTRAINT pkSegmentExtraLoss              PRIMARY KEY (SegmentExtraLossId),
    CONSTRAINT fkSegmentExtraLoss       FOREIGN KEY (SegmentId)       REFERENCES dbo.Segment (SegmentId)
                                             ON DELETE CASCADE,
    CONSTRAINT uqSegmentExtraLossName UNIQUE (SegmentId, Name), 
    CONSTRAINT ckSegmentExtraLossDpOrK CHECK ((DpBar IS NOT NULL AND ExtraK IS NULL) OR (DpBar IS NULL AND ExtraK IS NOT NULL)),
    CONSTRAINT ckSegmentExtraLossQty           CHECK (Quantity >= 1),
    CONSTRAINT ckSegmentExtraLossDpBar           CHECK (DpBar >= 0),
    CONSTRAINT ckSegmentExtraLossK  CHECK (ExtraK >= 0),
    --CONSTRAINT ckSegmentExtraLossCategory CHECK (Category != N'Fitting' And Category != N'Valve' And Category != N'Equipment'),
    CONSTRAINT ckSegmentExtraLossCategory CHECK (Category IN (N'Strainer', N'Flowmeter', N'Orifice', N'Nozzle', N'Other'))
    
);
GO


CREATE NONCLUSTERED INDEX ixSegmentExtraLossSegmentId ON dbo.SegmentExtraLoss (SegmentId);
GO

/* -----------------------------------------------------------------------------
   Valve - Armaturen mit Tag-Nummer, je Segment
   OpeningPct: Oeffnungsgrad (aus Python-Tabelle fittings.opening_pct)
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.Valve
(
    ValveId          INT           NOT NULL IDENTITY(1,1),
    Tag              NVARCHAR(20)  NOT NULL,         -- z. B. 'HV-1101'
    SegmentId        INT           NOT NULL,
    ComponentTypeId  INT           NOT NULL,         -- z. B. 'Globe', 'Gate', 'Ball'
    Category     NVARCHAR(20) NOT NULL CONSTRAINT dfValveCategory DEFAULT N'Valve',
    OpeningPct       DECIMAL(5,1)  NOT NULL CONSTRAINT dfValveOpening DEFAULT 100,
    IsControlValve   BIT           NOT NULL    CONSTRAINT dfValveControl DEFAULT 0,
    Characteristic   NVARCHAR(20)    NULL,
    Kvs               DECIMAL(10,3)            NULL,
    DatasheetDpBar    DECIMAL(8,3)           NULL,
    Actuator         NVARCHAR(12)  NOT NULL ,
    NormalPosition   NVARCHAR(2)   NOT NULL CONSTRAINT dfValvePosition DEFAULT N'NO',
    SafetyRelevant   BIT           NOT NULL CONSTRAINT dfValveSafety   DEFAULT 0,
    CONSTRAINT pkValve              PRIMARY KEY (ValveId),
    CONSTRAINT uqValveTag           UNIQUE (Tag),
    CONSTRAINT fkValveSegment       FOREIGN KEY (SegmentId)       REFERENCES dbo.Segment (SegmentId),
    CONSTRAINT fkValveType FOREIGN KEY (ComponentTypeId, Category) REFERENCES dbo.ComponentType (ComponentTypeId, Category),
    CONSTRAINT ckValveOpening       CHECK (OpeningPct BETWEEN 0 AND 100),
    CONSTRAINT ckValveCharacteristic      CHECK (Characteristic IN (N'Linear', N'Equal-Percentage', N'Quick-Opening')),
    CONSTRAINT ckValveKvs       CHECK (Kvs > 0),
    CONSTRAINT ckValveDatasheetDpBar       CHECK (DatasheetDpBar >=0),
    CONSTRAINT ckValveActuator      CHECK (Actuator IN (N'Manual', N'Pneumatic', N'Electric', N'Hydraulic')),
    CONSTRAINT ckValvePosition      CHECK (NormalPosition IN (N'NO', N'NC', N'LO', N'LC')),
                                    -- normal offen / geschlossen / verriegelt offen / verriegelt geschlossen
    CONSTRAINT ckValveControlOnly CHECK (IsControlValve = 1 OR (Kvs IS NULL AND DatasheetDpBar IS NULL AND Characteristic IS NULL)),
    CONSTRAINT ckValveKvsOrDp CHECK (Kvs IS NULL OR DatasheetDpBar IS NULL),
    CONSTRAINT ckValveKvsNeedsChar CHECK (Kvs IS NULL OR Characteristic IS NOT NULL),
    CONSTRAINT ckValveCategory CHECK (Category = N'Valve'),
    CONSTRAINT ckValveControlActuator CHECK (IsControlValve = 0 OR Actuator <> N'Manual')
    
);
GO

CREATE NONCLUSTERED INDEX ixValveSegment       ON dbo.Valve (SegmentId);
CREATE NONCLUSTERED INDEX ixValveComponentType ON dbo.Valve (ComponentTypeId);
GO

/* -----------------------------------------------------------------------------
   Inspection - Wanddickenmessungen je Segment (dynamische Daten)
   Die Prozedur uspInspectionAdd aktualisiert danach 
   Line.NextInspection und ggf. Line.Status.
   ----------------------------------------------------------------------------- */
CREATE TABLE dbo.Inspection
(
    InspectionId     INT           NOT NULL IDENTITY(1,1),
    Inspector         NVARCHAR(100)  NOT NULL,
    SegmentId           INT           NOT NULL,
    InspectionDate    DATE          NOT NULL CONSTRAINT dfInspectionDate DEFAULT CAST(GETDATE() AS DATE),
    WallThicknessMm       DECIMAL(6,2)  NOT NULL,         -- gemessene Restwanddicke
    Result             NVARCHAR(15)  NULL,             -- 'OK', 'Warning', 'Below Minimum'
    CONSTRAINT pkInspection          PRIMARY KEY (InspectionId),
    CONSTRAINT fkInspectionSegment   FOREIGN KEY (SegmentId)  REFERENCES dbo.Segment (SegmentId),
    CONSTRAINT uqInspectionSegmentDate UNIQUE (SegmentId, InspectionDate),
    CONSTRAINT ckInspectionWall      CHECK (WallThicknessMm > 0),
    CONSTRAINT ckInspectionDate      CHECK (InspectionDate <= CAST(GETDATE() AS DATE)),
    CONSTRAINT ckInspectionResult    CHECK (Result IS NULL OR Result IN (N'OK', N'Warning', N'Below Minimum'))
);
GO

-- haeufigste Abfrage: letzte Messung je Segment
CREATE NONCLUSTERED INDEX ixInspectionSegmentDate ON dbo.Inspection (SegmentId, InspectionDate DESC);

GO

/* -----------------------------------------------------------------------------
   CalcResult - Kalkulation je Segment (dynamische Daten)
   ----------------------------------------------------------------------------- */

CREATE TABLE dbo.CalcResult
(
    SegmentId     INT           NOT NULL,
    OperatingCaseId     INT           NOT NULL,
    LineId        INT           NOT NULL,
    VelocityMs   DECIMAL(8,3)          NOT NULL,
    Reynolds    DECIMAL(12,1)  NOT NULL,         -- Re
    FrictionFactor           DECIMAL(8,6)  NOT NULL,            
    HPipeM      DECIMAL(10,3)  NOT NULL,
    HFitM       DECIMAL(10,3)  NOT NULL,
    HValveM       DECIMAL(10,3)  NOT NULL, 
    HReducerM       DECIMAL(10,3)  NOT NULL,
    HExtraM       DECIMAL(10,3)  NOT NULL,
    HStaticM       DECIMAL(10,3)  NOT NULL,
    HFrictionM  AS (HPipeM + HFitM + HValveM + HReducerM + HExtraM) PERSISTED,   -- Reibung, immer >= 0
    HTotalM     AS (HPipeM + HFitM + HValveM + HReducerM + HExtraM + HStaticM) PERSISTED,
                                                    -- Reibung + Hoehenaenderung, kann negativ sein
    CalcAt  DATETIME2  NOT NULL CONSTRAINT dfCalcResultCalcAt DEFAULT SYSDATETIME(),


    CONSTRAINT pkCalcResult    PRIMARY KEY (SegmentId, OperatingCaseId ),
    CONSTRAINT fkCalcResultCase FOREIGN KEY (LineId, OperatingCaseId)  REFERENCES dbo.OperatingCase (LineId, OperatingCaseId),
    CONSTRAINT fkCalcResultSegment FOREIGN KEY (SegmentId, LineId)   REFERENCES dbo.Segment (SegmentId, LineId) ON DELETE CASCADE,
    CONSTRAINT ckCalcResultVelocity  CHECK (VelocityMs >= 0),
    CONSTRAINT ckCalcResultReynolds  CHECK (Reynolds >= 0),
    CONSTRAINT ckCalcResultFriction  CHECK (FrictionFactor > 0)
);
GO

CREATE NONCLUSTERED INDEX ixCalcResultCase ON dbo.CalcResult (LineId, OperatingCaseId);

GO


/* -----------------------------------------------------------------------------
   Kontrolle: Anzahl Tabellen (erwartet: 15)
   ----------------------------------------------------------------------------- */
SELECT COUNT(*) AS AnzahlTabellen
FROM sys.tables
WHERE is_ms_shipped = 0;
GO
