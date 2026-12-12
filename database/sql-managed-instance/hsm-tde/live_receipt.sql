SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @receipt uniqueidentifier = TRY_CONVERT(uniqueidentifier, '$(ReceiptId)');
DECLARE @mode varchar(8) = '$(Mode)';
IF @receipt IS NULL OR @mode NOT IN ('write', 'read') THROW 50000, 'Supply a receipt UUID and write or read mode.', 1;
IF DB_NAME() IN ('master', 'tempdb', 'model', 'msdb') THROW 50001, 'Select the designated nonproduction user database.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.dm_database_encryption_keys WHERE database_id = DB_ID() AND encryption_state = 3)
    THROW 50002, 'The selected database is not fully encrypted or encryption metadata is unavailable.', 1;

IF @mode = 'write'
BEGIN
    IF OBJECT_ID(N'dbo.ManagedHsmRotationReceipt', N'U') IS NULL
        CREATE TABLE dbo.ManagedHsmRotationReceipt (receipt uniqueidentifier NOT NULL PRIMARY KEY, marker varchar(32) NOT NULL);
    BEGIN TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM dbo.ManagedHsmRotationReceipt WITH (UPDLOCK, HOLDLOCK) WHERE receipt = @receipt)
        INSERT dbo.ManagedHsmRotationReceipt (receipt, marker) VALUES (@receipt, 'regional-tde-proof');
    COMMIT;
END;

IF OBJECT_ID(N'dbo.ManagedHsmRotationReceipt', N'U') IS NULL
    THROW 50003, 'The witness table is unavailable.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.ManagedHsmRotationReceipt WHERE receipt = @receipt AND marker = 'regional-tde-proof')
    THROW 50004, 'The original encrypted database receipt is missing.', 1;

SELECT @@SERVERNAME AS instance_name, DB_NAME() AS database_name, @receipt AS receipt, 'regional-tde-proof' AS marker,
       SYSUTCDATETIME() AS checked_at_utc,
       (SELECT CONVERT(varchar(128), encryptor_thumbprint, 2) FROM sys.dm_database_encryption_keys WHERE database_id = DB_ID()) AS encryptor_thumbprint;
