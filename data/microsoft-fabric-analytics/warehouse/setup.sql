IF OBJECT_ID('dbo.RetailLoadLock','U') IS NULL
BEGIN
    CREATE TABLE dbo.RetailLoadLock (lock_id INT NOT NULL, revision BIGINT NOT NULL);
    INSERT INTO dbo.RetailLoadLock VALUES (1,0);
END
GO
IF OBJECT_ID('dbo.RetailStage','U') IS NULL
    CREATE TABLE dbo.RetailStage (order_no VARCHAR(40) NOT NULL, line_no INT NOT NULL,
        sku VARCHAR(40) NOT NULL, category VARCHAR(80) NOT NULL, units INT NOT NULL, unit_cents BIGINT NOT NULL);
GO
IF OBJECT_ID('dbo.RetailProduct','U') IS NULL
    CREATE TABLE dbo.RetailProduct (sku VARCHAR(40) NOT NULL, category VARCHAR(80) NOT NULL);
GO
IF OBJECT_ID('dbo.RetailSale','U') IS NULL
    CREATE TABLE dbo.RetailSale (order_no VARCHAR(40) NOT NULL, line_no INT NOT NULL,
        sku VARCHAR(40) NOT NULL, units INT NOT NULL, unit_cents BIGINT NOT NULL, batch_id VARCHAR(64) NOT NULL);
GO
IF OBJECT_ID('dbo.RetailBatch','U') IS NULL
    CREATE TABLE dbo.RetailBatch (batch_id VARCHAR(64) NOT NULL, source_rows BIGINT NOT NULL, source_cents BIGINT NOT NULL);
GO
CREATE PROCEDURE dbo.ReconcileRetailSales
    @batch VARCHAR(64), @expected_rows BIGINT, @expected_cents BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    IF @expected_rows < 1 OR @expected_cents < 0
        THROW 51000, 'Invalid batch controls', 1;
    IF EXISTS (SELECT 1 FROM dbo.RetailStage WHERE
        LEN(order_no) = 0 OR LEN(sku) = 0 OR LEN(category) = 0 OR line_no < 1 OR
        units < 1 OR units > 1000000 OR unit_cents < 0 OR unit_cents > 1000000000)
        THROW 51001, 'Invalid sales line', 1;
    IF (SELECT COUNT_BIG(*) FROM dbo.RetailStage) <> @expected_rows OR
       (SELECT SUM(CAST(units AS BIGINT)*unit_cents) FROM dbo.RetailStage) <> @expected_cents
        THROW 51002, 'Source row or cent control mismatch', 1;
    IF EXISTS (SELECT order_no,line_no FROM dbo.RetailStage GROUP BY order_no,line_no HAVING COUNT_BIG(*) > 1)
        THROW 51003, 'Duplicate order line', 1;
    IF EXISTS (SELECT sku FROM dbo.RetailStage GROUP BY sku HAVING MIN(category) <> MAX(category)) OR
       EXISTS (SELECT 1 FROM dbo.RetailStage s JOIN dbo.RetailProduct p ON p.sku=s.sku WHERE s.category<>p.category)
        THROW 51004, 'Inconsistent product category', 1;

    IF EXISTS (SELECT 1 FROM dbo.RetailBatch WHERE batch_id=@batch)
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.RetailBatch WHERE batch_id=@batch AND
              (source_rows<>@expected_rows OR source_cents<>@expected_cents)) OR
           EXISTS (SELECT 1 FROM dbo.RetailStage s LEFT JOIN dbo.RetailSale f
              ON f.order_no=s.order_no AND f.line_no=s.line_no AND f.batch_id=@batch
              WHERE f.order_no IS NULL OR f.sku<>s.sku OR f.units<>s.units OR f.unit_cents<>s.unit_cents)
            THROW 51005, 'Batch ID already contains different sales', 1;
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM dbo.RetailStage s JOIN dbo.RetailSale f ON s.order_no=f.order_no AND s.line_no=f.line_no)
        THROW 51006, 'Order line already published by another batch', 1;
    INSERT INTO dbo.RetailProduct(sku,category)
        SELECT DISTINCT s.sku,s.category FROM dbo.RetailStage s
        WHERE NOT EXISTS (SELECT 1 FROM dbo.RetailProduct p WHERE p.sku=s.sku);
    INSERT INTO dbo.RetailSale(order_no,line_no,sku,units,unit_cents,batch_id)
        SELECT order_no,line_no,sku,units,unit_cents,@batch FROM dbo.RetailStage;
    INSERT INTO dbo.RetailBatch(batch_id,source_rows,source_cents) VALUES (@batch,@expected_rows,@expected_cents);
END
GO
CREATE VIEW dbo.RetailCategorySales AS
SELECT p.category, COUNT_BIG(*) AS sale_lines, SUM(CAST(f.units AS BIGINT)) AS units,
       SUM(CAST(f.units AS BIGINT)*f.unit_cents) AS gross_cents
FROM dbo.RetailSale f JOIN dbo.RetailProduct p ON p.sku=f.sku
GROUP BY p.category;
