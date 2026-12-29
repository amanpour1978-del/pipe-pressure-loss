--------------------------------------------------
                   --- Sicht I ---
--------------------------------------------------

USE [PipingHydraulics]
GO

/****** Objekt:  View [dbo].[vwPipeClassLength]    Skriptdatum: 15.12.2026 11:34:52 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER VIEW [dbo].[vwPipeClassLength]
AS
SELECT         dbo.PlantUnit.Code AS UnitCode, dbo.PipeClass.Code AS PipeClassCode, COUNT(dbo.Segment.SegmentId) AS SegmentCount, SUM(dbo.Segment.LengthM) AS TotalLengthM
FROM            dbo.Line INNER JOIN
                         dbo.PlantUnit ON dbo.Line.PlantUnitId = dbo.PlantUnit.PlantUnitId INNER JOIN
                         dbo.Segment ON dbo.Line.LineId = dbo.Segment.LineId INNER JOIN
                         dbo.PipeClass ON dbo.Segment.PipeClassId = dbo.PipeClass.PipeClassId
GROUP BY dbo.PlantUnit.Code, dbo.PipeClass.Code
HAVING        (SUM(dbo.Segment.LengthM) > 200)

GO

--------------------------------------------------
                 --- Sicht II ---
--------------------------------------------------

USE [PipingHydraulics]
GO

/****** Objekt:  View [dbo].[vwEquipmentSpare]    Skriptdatum: 15.12.2026 11:33:55 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER VIEW dbo.vwEquipmentSpare
AS
SELECT  m.Tag               AS MainTag,
        m.OperatingStatus   AS MainStatus,
        sp.Tag              AS SpareTag,
        sp.OperatingStatus  AS SpareStatus
FROM dbo.Equipment AS m
LEFT JOIN dbo.Equipment AS sp ON sp.SpareForId = m.EquipmentId
WHERE m.SpareForId IS NULL;   -- nur Hauptequipment
GO

--------------------------------------------------
                --- Sicht III ---
--------------------------------------------------

USE PipingHydraulics;
GO

CREATE OR ALTER VIEW dbo.vwSegmentInput
AS       
SELECT  l.LineNumber,
        l.LineId,                 
        oc.OperatingCaseId,       
        oc.CaseName,
        oc.FlowM3h,
        oc.DensityKgM3,
        oc.ViscosityCst,
        s.SegmentId,
        s.Seq,
        s.Nps,
        s.Schedule,
        ps.OuterDiameterMm,
        ps.OuterDiameterMm - 2 * ps.WallThicknessMm AS InnerDiameterMm,   
        pc.RoughnessMm,                                                   
        s.LengthM,
        s.DzM,
        s.ReducerAngleDeg,
        ISNULL((                                                          
            SELECT ct.Name     AS name,
                   sf.Quantity AS quantity
            FROM dbo.SegmentFitting AS sf
            INNER JOIN dbo.ComponentType AS ct ON ct.ComponentTypeId = sf.ComponentTypeId
            WHERE sf.SegmentId = s.SegmentId                               
            FOR JSON PATH
        ), N'[]') AS FittingsJson,
         
        ISNULL((
            SELECT v.Tag            AS tag,
                   ct.Name          AS type,
                   ct.DefaultK      AS default_k,
                   v.OpeningPct     AS opening_pct,
                   v.IsControlValve AS is_control_valve,
                   v.Characteristic AS characteristic,
                   v.Kvs            AS kvs,
                   v.DatasheetDpBar AS datasheet_dp_bar
            FROM dbo.Valve AS v
            INNER JOIN dbo.ComponentType AS ct ON ct.ComponentTypeId = v.ComponentTypeId
            WHERE v.SegmentId = s.SegmentId
            FOR JSON PATH, INCLUDE_NULL_VALUES
        ), N'[]') AS ValvesJson,
        ISNULL((
            SELECT x.Name     AS name,
                   x.Category AS category,
                   x.Quantity AS quantity,
                   x.DpBar    AS dp_bar,
                   x.ExtraK   AS extra_k
            FROM dbo.SegmentExtraLoss AS x
            WHERE x.SegmentId = s.SegmentId
            FOR JSON PATH, INCLUDE_NULL_VALUES
        ), N'[]') AS ExtraLossJson
FROM dbo.Segment AS s

INNER JOIN dbo.Line          AS l  ON l.LineId  = s.LineId
INNER JOIN dbo.OperatingCase AS oc ON oc.LineId = l.LineId
INNER JOIN dbo.PipeSize      AS ps ON ps.Nps = s.Nps AND ps.Schedule = s.Schedule   
INNER JOIN dbo.PipeClass     AS pc ON pc.PipeClassId = s.PipeClassId                

GO

--------------------------------------------------
                --- Sicht IV ---
--------------------------------------------------

-- Sicht 1: vwValveList (INNER JOIN) - alle Armaturen mit Leitung, Segment und Typ
CREATE OR ALTER VIEW dbo.vwValveList
AS
SELECT  l.LineNumber,
        s.Seq,
        v.Tag,
        ct.Name        AS ValveType,
        v.OpeningPct,
        v.IsControlValve,
        v.Actuator
FROM dbo.Valve AS v
INNER JOIN dbo.Segment       AS s  ON s.SegmentId        = v.SegmentId
INNER JOIN dbo.Line          AS l  ON l.LineId           = s.LineId
INNER JOIN dbo.ComponentType AS ct ON ct.ComponentTypeId = v.ComponentTypeId;
GO