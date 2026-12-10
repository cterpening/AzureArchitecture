-- Install once in the Azure SQL database, using an account that can create these objects.
IF OBJECT_ID('dbo.WhBatch', 'U') IS NULL
    CREATE TABLE dbo.WhBatch (BatchId int PRIMARY KEY CHECK (BatchId > 0), ExpectedRows int NOT NULL CHECK (ExpectedRows >= 0));
GO
IF OBJECT_ID('dbo.WhSaleStage', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.WhSaleStage (
        BatchId int NOT NULL, SaleId int NOT NULL, CustomerId int NOT NULL,
        CustomerName nvarchar(120) NOT NULL, AmountCents bigint NOT NULL CHECK (AmountCents >= 0)
    );
    CREATE INDEX IX_WhSaleStage_Batch ON dbo.WhSaleStage (BatchId, SaleId);
END;
GO
IF OBJECT_ID('dbo.WhCustomer', 'U') IS NULL
    CREATE TABLE dbo.WhCustomer (CustomerId int PRIMARY KEY, CustomerName nvarchar(120) NOT NULL);
GO
IF OBJECT_ID('dbo.WhSale', 'U') IS NULL
    CREATE TABLE dbo.WhSale (SaleId int PRIMARY KEY, CustomerId int NOT NULL REFERENCES dbo.WhCustomer(CustomerId), AmountCents bigint NOT NULL);
GO
IF OBJECT_ID('dbo.WhCursor', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.WhCursor (Singleton int PRIMARY KEY CHECK (Singleton = 1), LastBatch int NOT NULL);
    INSERT INTO dbo.WhCursor VALUES (1, 0);
END;
GO
CREATE PROCEDURE dbo.LoadWarehouseBatch @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @expected int;
        IF @BatchId IS NULL OR @BatchId < 1
            THROW 50001, 'Supply a positive batch ID.', 1;
        -- Claim only the next batch. The checkpoint commits or rolls back with both tables.
        UPDATE dbo.WhCursor SET LastBatch = @BatchId WHERE Singleton = 1 AND LastBatch = @BatchId - 1;
        IF @@ROWCOUNT = 0
        BEGIN
            IF EXISTS (SELECT 1 FROM dbo.WhCursor WHERE Singleton = 1 AND LastBatch >= @BatchId)
            BEGIN
                COMMIT TRANSACTION;
                RETURN;
            END;
            THROW 50002, 'Load the preceding batch first.', 1;
        END;

        SELECT @expected = ExpectedRows FROM dbo.WhBatch WHERE BatchId = @BatchId;
        SELECT SaleId, CustomerId, CustomerName, AmountCents INTO #incoming
        FROM dbo.WhSaleStage WHERE BatchId = @BatchId;
        IF @expected IS NULL OR @expected <> (SELECT COUNT_BIG(*) FROM #incoming)
            THROW 50003, 'Publish the complete staged batch before loading.', 1;
        -- A display label has a single spelling in a batch, even under a case-insensitive database collation.
        IF EXISTS (SELECT CustomerId FROM #incoming GROUP BY CustomerId
                   HAVING COUNT(DISTINCT CONVERT(varbinary(240), CustomerName)) > 1
                       OR MIN(DATALENGTH(CustomerName)) <> MAX(DATALENGTH(CustomerName)))
            THROW 50004, 'Conflicting dimension rows for one customer.', 1;
        IF EXISTS (SELECT SaleId FROM #incoming GROUP BY SaleId HAVING COUNT(DISTINCT CustomerId) > 1 OR COUNT(DISTINCT AmountCents) > 1)
            THROW 50005, 'Conflicting fact rows for one sale.', 1;

        SELECT DISTINCT CustomerId, CustomerName INTO #customers FROM #incoming;
        SELECT DISTINCT SaleId, CustomerId, AmountCents INTO #sales FROM #incoming;
        UPDATE d SET CustomerName = s.CustomerName
        FROM dbo.WhCustomer AS d JOIN #customers AS s ON s.CustomerId = d.CustomerId;
        INSERT INTO dbo.WhCustomer (CustomerId, CustomerName)
        SELECT s.CustomerId, s.CustomerName FROM #customers AS s
        WHERE NOT EXISTS (SELECT 1 FROM dbo.WhCustomer AS d WHERE d.CustomerId = s.CustomerId);

        UPDATE f SET CustomerId = s.CustomerId, AmountCents = s.AmountCents
        FROM dbo.WhSale AS f JOIN #sales AS s ON s.SaleId = f.SaleId;
        INSERT INTO dbo.WhSale (SaleId, CustomerId, AmountCents)
        SELECT s.SaleId, s.CustomerId, s.AmountCents FROM #sales AS s
        WHERE NOT EXISTS (SELECT 1 FROM dbo.WhSale AS f WHERE f.SaleId = s.SaleId);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
CREATE VIEW dbo.WhSalesByCustomer AS
SELECT d.CustomerId, d.CustomerName, COUNT_BIG(*) AS SaleCount, SUM(CAST(f.AmountCents AS decimal(38,0))) AS TotalCents
FROM dbo.WhCustomer AS d JOIN dbo.WhSale AS f ON d.CustomerId = f.CustomerId
GROUP BY d.CustomerId, d.CustomerName;
GO
