-- Run once in the source SQL Server database. The producer owns these two tables.
CREATE TABLE dbo.FinanceSourceBatch (
    BatchDate date NOT NULL PRIMARY KEY,
    ExpectedRows bigint NOT NULL CHECK (ExpectedRows >= 0),
    IsClosed bit NOT NULL
);
GO
CREATE TABLE dbo.FinanceExport (
    BatchDate date NOT NULL REFERENCES dbo.FinanceSourceBatch(BatchDate),
    TransactionId bigint NOT NULL,
    Revision int NOT NULL,
    AccountId int NOT NULL,
    AmountCents bigint NOT NULL,
    Memo nvarchar(200) NULL
);
CREATE INDEX IX_FinanceExport_Batch ON dbo.FinanceExport(BatchDate);
GO
CREATE PROCEDURE dbo.ReadFinanceBatch @BatchDate date
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @expected bigint;
    SELECT @expected = ExpectedRows FROM dbo.FinanceSourceBatch WHERE BatchDate = @BatchDate AND IsClosed = 1;
    IF @expected IS NULL OR @expected <> (SELECT COUNT_BIG(*) FROM dbo.FinanceExport WHERE BatchDate = @BatchDate)
        THROW 51001, 'Publish a complete, closed source extract before ingestion.', 1;

    SELECT TransactionId, Revision, AccountId, AmountCents, Memo
    FROM dbo.FinanceExport
    WHERE BatchDate = @BatchDate;
END;
GO
