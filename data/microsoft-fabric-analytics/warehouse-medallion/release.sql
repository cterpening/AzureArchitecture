CREATE PROCEDURE silver.ConformDeliveries @batch VARCHAR(64)
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM bronze.DeliveryEvent WHERE batch_id=@batch)
        THROW 51100, 'Missing bronze batch', 1;
    IF EXISTS (SELECT 1 FROM bronze.DeliveryEvent WHERE batch_id=@batch AND
        (LEN(TRIM(shipment))=0 OR LEN(TRIM(carrier))=0 OR LEN(TRIM(minutes_text))=0 OR
        TRY_CAST(revision_text AS INT) IS NULL OR TRY_CAST(revision_text AS INT)<1 OR
        TRY_CAST(minutes_text AS INT) IS NULL OR TRY_CAST(minutes_text AS INT)<0 OR
        TRY_CAST(sla_text AS INT) IS NULL OR TRY_CAST(sla_text AS INT)<1))
        THROW 51101, 'Invalid delivery measurement or revision', 1;

    IF EXISTS (SELECT 1 FROM bronze.DeliveryEvent WHERE batch_id=@batch
        GROUP BY UPPER(TRIM(shipment)),CAST(revision_text AS INT)
        HAVING MIN(UPPER(TRIM(carrier)))<>MAX(UPPER(TRIM(carrier))) OR
               MIN(CAST(minutes_text AS INT))<>MAX(CAST(minutes_text AS INT)) OR
               MIN(CAST(sla_text AS INT))<>MAX(CAST(sla_text AS INT)))
        THROW 51102, 'Conflicting values for one shipment revision', 1;

    DELETE FROM silver.Delivery WHERE batch_id=@batch;
    WITH ranked AS (
        SELECT UPPER(TRIM(shipment)) AS shipment, CAST(revision_text AS INT) AS revision_no,
               UPPER(TRIM(carrier)) AS carrier,CAST(minutes_text AS INT) AS minutes,CAST(sla_text AS INT) AS sla,
               ROW_NUMBER() OVER (PARTITION BY UPPER(TRIM(shipment)) ORDER BY CAST(revision_text AS INT) DESC) AS rn
        FROM bronze.DeliveryEvent WHERE batch_id=@batch
    )
    INSERT INTO silver.Delivery(batch_id,shipment,revision_no,carrier,delivery_minutes,sla_minutes)
        SELECT @batch,shipment,revision_no,carrier,minutes,sla FROM ranked WHERE rn=1;
END
GO
CREATE PROCEDURE gold.RefreshDeliveryBatch
    @batch VARCHAR(64), @expected_shipments BIGINT, @expected_on_time BIGINT, @expected_late_minutes BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM gold.CarrierBatch WHERE batch_id=@batch;
    INSERT INTO gold.CarrierBatch(batch_id,carrier,shipments,on_time,late_minutes)
        SELECT @batch,carrier,COUNT_BIG(*),
            SUM(CAST(CASE WHEN delivery_minutes<=sla_minutes THEN 1 ELSE 0 END AS BIGINT)),
            SUM(CAST(CASE WHEN delivery_minutes>sla_minutes THEN delivery_minutes-sla_minutes ELSE 0 END AS BIGINT))
        FROM silver.Delivery WHERE batch_id=@batch GROUP BY carrier;
    IF NOT EXISTS (SELECT 1 FROM gold.CarrierBatch WHERE batch_id=@batch) OR
       EXISTS (SELECT batch_id FROM gold.CarrierBatch WHERE batch_id=@batch GROUP BY batch_id
               HAVING SUM(shipments)<>@expected_shipments OR SUM(on_time)<>@expected_on_time OR SUM(late_minutes)<>@expected_late_minutes)
        THROW 51103, 'Gold control totals do not match', 1;
END
GO
CREATE VIEW gold.DeliveryPerformance AS
SELECT batch_id,carrier,shipments,on_time,late_minutes FROM gold.CarrierBatch;

GO
CREATE PROCEDURE gold.ProcessDeliveryBatch
    @build VARCHAR(64), @batch VARCHAR(64), @raw BIGINT, @shipments BIGINT, @on_time BIGINT, @late_minutes BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.DeliveryWriteLock SET revision=revision+1 WHERE lock_id=1;
        IF NOT EXISTS (SELECT 1 FROM dbo.DeliveryWriteLock WHERE lock_id=1 AND build_id=@build)
            THROW 51104, 'Pipeline release differs from the installed release', 1;
        IF (SELECT COUNT_BIG(*) FROM bronze.DeliveryEvent WHERE batch_id=@batch)<>@raw
            THROW 51105, 'Pipeline bronze row control mismatch', 1;
        EXEC silver.ConformDeliveries @batch;
        EXEC gold.RefreshDeliveryBatch @batch,@shipments,@on_time,@late_minutes;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT>0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
