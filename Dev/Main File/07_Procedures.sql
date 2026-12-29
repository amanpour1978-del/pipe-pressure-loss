USE PipingHydraulics;
GO

-- =============================================
-- Author      : Mohammad Amanpour
-- Create date : 16.12.2026
-- Prozedur    : uspInspectionAdd
-- Zweck       : Wanddickenpruefung erfassen. Prueft die Eingaben,
--               bewertet die Messung (sfInspectionResult) und speichert sie.
-- Aendert     : Inspection (INSERT), Line.NextInspection,
--               Line.Status -> 'Blocked' bei 'Below Minimum' (Entsperren manuell)
-- Rueckgabe   : 0 = OK, 1..5 = Eingabefehler, 9 = Fehler beim Speichern; Text in @Message
-- Nutzt       : dbo.sfNominalWallMm, dbo.sfInspectionResult
-- =============================================

CREATE OR ALTER PROCEDURE dbo.uspInspectionAdd
    @LineNumber      NVARCHAR(30),
    @Seq             INT,
    @Inspector       NVARCHAR(100),
    @WallThicknessMm DECIMAL(6,2),
    @InspectionDate  DATE = NULL,          -- leer = heute
    @Message         NVARCHAR(400) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

        DECLARE @SegmentId      INT,
            @LineId         INT,
            @NominalMm      DECIMAL(6,2),
            @Result         NVARCHAR(20),
            @IntervalMonths SMALLINT,
            @LastDate       DATE,
            @NextDate       DATE;

    SET @Inspector = TRIM(@Inspector);
    IF @InspectionDate IS NULL
        SET @InspectionDate = CAST(GETDATE() AS DATE);

    -- 1) Pruefer
    IF @Inspector IS NULL OR @Inspector = N''
    BEGIN
        SET @Message = N'Fehler: Name des Pruefers fehlt.';
        RETURN 1;
    END;

    -- 2) Segment ueber Leitungsnummer + Seq suchen
    SELECT @SegmentId = s.SegmentId,
           @LineId    = s.LineId
    FROM dbo.Segment AS s
    INNER JOIN dbo.Line AS l ON l.LineId = s.LineId
    WHERE l.LineNumber = @LineNumber AND s.Seq = @Seq;

    IF @SegmentId IS NULL
    BEGIN
        SET @Message = CONCAT(N'Fehler: Segment ', @Seq, N' auf Leitung ',
                              @LineNumber, N' existiert nicht.');
        RETURN 2;
    END;

    -- 3) Datum nicht in der Zukunft
    IF @InspectionDate > CAST(GETDATE() AS DATE)
    BEGIN
        SET @Message = CONCAT(N'Fehler: Pruefdatum ', @InspectionDate,
                              N' liegt in der Zukunft.');
        RETURN 3;
    END;

    -- 4) Wanddicke plausibel
    SET @NominalMm = dbo.sfNominalWallMm(@SegmentId);

    IF @WallThicknessMm IS NULL OR @WallThicknessMm <= 0
       OR @WallThicknessMm > 1.25 * @NominalMm
    BEGIN
        SET @Message = CONCAT(N'Fehler: Wanddicke ', @WallThicknessMm,
                              N' mm unplausibel (Nennwand ', @NominalMm, N' mm).');
        RETURN 4;
    END;

    -- 5) Doppelte Pruefung
    IF EXISTS (SELECT 1 FROM dbo.Inspection
               WHERE SegmentId = @SegmentId AND InspectionDate = @InspectionDate)
    BEGIN
        SET @Message = CONCAT(N'Fehler: Fuer dieses Segment existiert am ',
                              @InspectionDate, N' bereits eine Pruefung.');
        RETURN 5;
    END;

    -- Bewertung + Speichern

        -- Bewertung
    SET @Result = dbo.sfInspectionResult(@SegmentId, @WallThicknessMm);

    -- Speichern: Inspection + Line in EINER Transaktion
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO dbo.Inspection (Inspector, SegmentId, InspectionDate, WallThicknessMm, Result)
        VALUES (@Inspector, @SegmentId, @InspectionDate, @WallThicknessMm, @Result);

        -- juengste Pruefung der Leitung (nicht unbedingt die gerade erfasste!)
        SELECT @LastDate = MAX(i.InspectionDate)
        FROM dbo.Inspection AS i
        INNER JOIN dbo.Segment AS s ON s.SegmentId = i.SegmentId
        WHERE s.LineId = @LineId;

        -- kuerzestes Pruefintervall der Rohrklassen dieser Leitung
        SELECT @IntervalMonths = MIN(pc.InspectionIntervalMonths)
        FROM dbo.Segment AS s
        INNER JOIN dbo.PipeClass AS pc ON pc.PipeClassId = s.PipeClassId
        WHERE s.LineId = @LineId;

        SET @NextDate = DATEADD(MONTH, @IntervalMonths, @LastDate);

        UPDATE dbo.Line
        SET NextInspection = @NextDate,
            Status = CASE WHEN @Result = N'Below Minimum' AND Status = N'In Service'
                          THEN N'Blocked'
                          ELSE Status END
        WHERE LineId = @LineId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @Message = CONCAT(N'Fehler beim Speichern: ', ERROR_MESSAGE());
        RETURN 9;
    END CATCH;

    SET @Message = CONCAT(N'OK: Pruefung gespeichert. Ergebnis: ', @Result,
                          N' (gemessen ', @WallThicknessMm, N' mm, Nennwand ', @NominalMm,
                          N' mm). Naechste Pruefung der Leitung: ', @NextDate,
                          CASE WHEN @Result = N'Below Minimum'
                               THEN N'. Leitung GESPERRT (Blocked).' ELSE N'.' END);
    RETURN 0;
END;
GO