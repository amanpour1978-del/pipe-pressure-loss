USE [PipingHydraulics]
GO
/****** Objekt:  Trigger [dbo].[trSegmentInvalidateCalc]    Skriptdatum: 16.12.2026 12:20:05 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-- =============================================
-- Author:		Mohammad Amanpour
-- Create date: 16.12.2026
-- Description:	Aendert sich die Geometrie eines Segments, sind die
--           gespeicherten Hydraulikergebnisse (CalcResult) veraltet
--           und werden geloescht.
-- =============================================
CREATE OR ALTER TRIGGER dbo.trSegmentInvalidateCalc 
   ON  [dbo].[Segment]
   AFTER UPDATE
AS 
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    -- Insert statements for trigger here
	 IF NOT (UPDATE(Nps) OR UPDATE(Schedule) OR UPDATE(PipeClassId)
            OR UPDATE(LengthM) OR UPDATE(DzM) OR UPDATE(ReducerAngleDeg))
        RETURN;

    -- Nur Segmente, deren Werte sich wirklich geaendert haben
    DELETE cr
    FROM dbo.CalcResult AS cr
    INNER JOIN inserted AS i ON i.SegmentId = cr.SegmentId
    INNER JOIN deleted  AS d ON d.SegmentId = i.SegmentId
    WHERE i.Nps         <> d.Nps
       OR i.Schedule    <> d.Schedule
       OR i.PipeClassId <> d.PipeClassId
       OR i.LengthM     <> d.LengthM
       OR i.DzM         <> d.DzM
       OR ISNULL(i.ReducerAngleDeg, -1) <> ISNULL(d.ReducerAngleDeg, -1);

END
GO