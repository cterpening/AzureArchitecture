-- Run once in the Azure SQL serving database.
CREATE TABLE dbo.FinanceGoldStage (
    RunId varchar(36) NOT NULL, BatchDate date NOT NULL, AccountId int NOT NULL,
    TransactionCount bigint NOT NULL, TotalCents decimal(38,0) NOT NULL,
    PRIMARY KEY (RunId, AccountId)
);
CREATE TABLE dbo.FinancePublication (
    BatchDate date NOT NULL PRIMARY KEY, RawCount bigint NOT NULL,
    SilverCount bigint NOT NULL, GoldCount bigint NOT NULL
);
CREATE TABLE dbo.FinanceAccountSnapshot (
    BatchDate date NOT NULL REFERENCES dbo.FinancePublication(BatchDate),
    AccountId int NOT NULL, TransactionCount bigint NOT NULL, TotalCents decimal(38,0) NOT NULL,
    PRIMARY KEY (BatchDate, AccountId)
);
GO
CREATE PROCEDURE dbo.PublishFinanceBatch
    @RunId varchar(36), @BatchDate date, @RawCount bigint, @SilverCount bigint, @GoldCount bigint,
    @TotalCents decimal(38,0)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @existing bigint;
        SELECT @existing = RawCount FROM dbo.FinancePublication WITH (UPDLOCK, HOLDLOCK) WHERE BatchDate = @BatchDate;
        IF @RunId IS NULL OR @BatchDate IS NULL OR @RawCount IS NULL OR @SilverCount IS NULL OR @GoldCount IS NULL
           OR @TotalCents IS NULL OR @RawCount < @SilverCount OR @SilverCount < @GoldCount OR @GoldCount < 0
           OR EXISTS (SELECT 1 FROM dbo.FinanceGoldStage WHERE RunId = @RunId AND (BatchDate <> @BatchDate OR TransactionCount < 1))
           OR @GoldCount <> (SELECT COUNT_BIG(*) FROM dbo.FinanceGoldStage WHERE RunId = @RunId)
           OR @SilverCount <> (SELECT COALESCE(SUM(TransactionCount), 0) FROM dbo.FinanceGoldStage WHERE RunId = @RunId)
           OR @TotalCents <> (SELECT COALESCE(SUM(TotalCents), 0) FROM dbo.FinanceGoldStage WHERE RunId = @RunId)
            THROW 51002, 'Staging and Delta counts differ. Publication was stopped.', 1;

        IF @existing IS NULL
        BEGIN
            INSERT dbo.FinancePublication (BatchDate, RawCount, SilverCount, GoldCount)
            VALUES (@BatchDate, @RawCount, @SilverCount, @GoldCount);
            INSERT dbo.FinanceAccountSnapshot (BatchDate, AccountId, TransactionCount, TotalCents)
            SELECT BatchDate, AccountId, TransactionCount, TotalCents FROM dbo.FinanceGoldStage WHERE RunId = @RunId;
        END
        ELSE IF EXISTS (SELECT 1 FROM dbo.FinancePublication WHERE BatchDate = @BatchDate
                        AND (RawCount <> @RawCount OR SilverCount <> @SilverCount OR GoldCount <> @GoldCount))
             OR EXISTS (SELECT AccountId, TransactionCount, TotalCents FROM dbo.FinanceGoldStage WHERE RunId = @RunId
                        EXCEPT SELECT AccountId, TransactionCount, TotalCents FROM dbo.FinanceAccountSnapshot WHERE BatchDate = @BatchDate)
            THROW 51003, 'The closed batch already has a different published snapshot.', 1;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
