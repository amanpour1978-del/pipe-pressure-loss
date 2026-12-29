USE PipingHydraulics;
GO

---------------------------------------------------------
                  --- Tabellenwertfunktion ---
---------------------------------------------------------
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-- =============================================
-- Author:		Mohammad Amanpour
-- Create date: 15.12.2026
-- Description:	Piping Hydraulics
-- =============================================
CREATE OR ALTER FUNCTION dbo.tfPipeClassLength 
(	
	-- Add the parameters for the function here
@MinLengthM DECIMAL (9,2)
)
RETURNS TABLE 
AS
RETURN 
(
	-- Add the SELECT statement with parameter references here
	SELECT         dbo.PlantUnit.Code AS UnitCode, dbo.PipeClass.Code AS PipeClassCode, COUNT(dbo.Segment.SegmentId) AS SegmentCount, SUM(dbo.Segment.LengthM) AS TotalLengthM
FROM            dbo.Line INNER JOIN
                         dbo.PlantUnit ON dbo.Line.PlantUnitId = dbo.PlantUnit.PlantUnitId INNER JOIN
                         dbo.Segment ON dbo.Line.LineId = dbo.Segment.LineId INNER JOIN
                         dbo.PipeClass ON dbo.Segment.PipeClassId = dbo.PipeClass.PipeClassId
GROUP BY dbo.PlantUnit.Code, dbo.PipeClass.Code
HAVING        (SUM(dbo.Segment.LengthM) > @MinLengthM)
)
GO
---------------------------------------------------------
                  --- Skalarwertfunktion I ---
                  --- sfCorrosionAllowanceMm ---
---------------------------------------------------------
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-- =============================================
-- Author:		Mohammad Amanpour
-- Create date: 15.12.2026
-- Description:	Korrosionszuschlag (CA) eines Segments aus PipeClass
-- =============================================
CREATE OR ALTER FUNCTION dbo.sfCorrosionAllowanceMm 
(
	-- Add the parameters for the function here
	@SegmentId INT
)
RETURNS DECIMAL(4,2)
AS
BEGIN
	-- Declare the return variable here
	DECLARE @CaMm DECIMAL(4,2);

    

	-- Add the T-SQL statements to compute the return value here
	SELECT @CaMm = pc.CorrosionAllowanceMm
    FROM dbo.Segment AS s
    INNER JOIN dbo.PipeClass AS pc ON pc.PipeClassId = s.PipeClassId
    WHERE s.SegmentId = @SegmentId;

	-- Return the result of the function
	RETURN @CaMm;

END
GO
---------------------------------------------------------
                  --- Skalarwertfunktion II ---
                  --- sfNominalWallMm ---
---------------------------------------------------------
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-- =============================================
-- Author:		Mohammad Amanpour
-- Create date: 15.12.2026
-- Description:	Nennwanddicke eines Segments aus PipeSize
-- =============================================
CREATE OR ALTER FUNCTION dbo.sfNominalWallMm 
(
	-- Add the parameters for the function here
	@SegmentId INT
)
RETURNS DECIMAL(6,2)
AS
BEGIN
	-- Declare the return variable here
	DECLARE @WallMm DECIMAL (6,2)

	-- Add the T-SQL statements to compute the return value here
	SELECT @WallMm= ps.WallThicknessMm
	FROM dbo.Segment as s
	INNER JOIN dbo.PipeSize as ps on  ps.Nps = s.Nps and ps.Schedule = s.Schedule
	WHERE s.SegmentId = @SegmentId


	-- Return the result of the function
	RETURN @WallMm

END
GO
---------------------------------------------------------
                  --- Skalarwertfunktion III ---
                  --- sfInspectionResult ---
---------------------------------------------------------
-- =============================================
-- Funktion : sfInspectionResult
-- Zweck    : Bewertung einer Wanddickenmessung (vereinfacht):
--            t_neu,min = 0,875 * t_nenn  (Walztoleranz 12,5 % nach ASME/ASTM)
--            t >= t_neu,min        -> OK
--            t >= t_neu,min - CA   -> Warning        (CA teilweise verbraucht)
--            t <  t_neu,min - CA   -> Below Minimum  (CA vollstaendig verbraucht)
-- Rueckgabe: NULL bei ungueltiger Eingabe
-- Nutzt    : dbo.sfNominalWallMm, dbo.sfCorrosionAllowanceMm
-- =============================================
CREATE OR ALTER FUNCTION dbo.sfInspectionResult
(
    @SegmentId INT,
    @WallMm    DECIMAL(6,2)
)
RETURNS NVARCHAR(20)
AS
BEGIN
    DECLARE @NominalMm DECIMAL(6,2) = dbo.sfNominalWallMm(@SegmentId);
    DECLARE @CaMm      DECIMAL(4,2) = dbo.sfCorrosionAllowanceMm(@SegmentId);
    DECLARE @MinNewMm  DECIMAL(8,4) = 0.875 * @NominalMm;
    DECLARE @Result    NVARCHAR(20);

    IF @NominalMm IS NULL OR @NominalMm <= 0 OR @CaMm IS NULL
       OR @WallMm IS NULL OR @WallMm <= 0
        SET @Result = NULL;
    ELSE IF @WallMm >= @MinNewMm
        SET @Result = N'OK';
    ELSE IF @WallMm >= @MinNewMm - @CaMm
        SET @Result = N'Warning';
    ELSE
        SET @Result = N'Below Minimum';

    RETURN @Result;
END;
GO