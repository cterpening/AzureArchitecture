IF SCHEMA_ID('bronze') IS NULL EXEC('CREATE SCHEMA bronze');
IF SCHEMA_ID('silver') IS NULL EXEC('CREATE SCHEMA silver');
IF SCHEMA_ID('gold') IS NULL EXEC('CREATE SCHEMA gold');
GO
IF OBJECT_ID('bronze.DeliveryEvent','U') IS NULL
    CREATE TABLE bronze.DeliveryEvent (batch_id VARCHAR(64) NOT NULL, shipment VARCHAR(64) NOT NULL,
        revision_text VARCHAR(20) NOT NULL, carrier VARCHAR(64) NOT NULL, minutes_text VARCHAR(20) NOT NULL, sla_text VARCHAR(20) NOT NULL);
IF OBJECT_ID('silver.Delivery','U') IS NULL
    CREATE TABLE silver.Delivery (batch_id VARCHAR(64) NOT NULL, shipment VARCHAR(64) NOT NULL,
        revision_no INT NOT NULL, carrier VARCHAR(64) NOT NULL, delivery_minutes INT NOT NULL, sla_minutes INT NOT NULL);
IF OBJECT_ID('gold.CarrierBatch','U') IS NULL
    CREATE TABLE gold.CarrierBatch (batch_id VARCHAR(64) NOT NULL, carrier VARCHAR(64) NOT NULL,
        shipments BIGINT NOT NULL, on_time BIGINT NOT NULL, late_minutes BIGINT NOT NULL);
IF OBJECT_ID('dbo.DeliveryRelease','U') IS NULL
    CREATE TABLE dbo.DeliveryRelease (build_id VARCHAR(64) NOT NULL, batch_id VARCHAR(64) NOT NULL, source_rows BIGINT NOT NULL,
        shipments BIGINT NOT NULL, on_time BIGINT NOT NULL, late_minutes BIGINT NOT NULL);
IF OBJECT_ID('dbo.DeliveryWriteLock','U') IS NULL
BEGIN
    CREATE TABLE dbo.DeliveryWriteLock (lock_id INT NOT NULL, revision BIGINT NOT NULL, build_id VARCHAR(64) NULL);
    INSERT INTO dbo.DeliveryWriteLock VALUES (1,0,NULL);
END
