-- Run with sqlcmd in the catalog database as the configured Entra administrator.
-- Supply the managed identities' application (client) IDs, used as SIDs by Azure SQL.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
DECLARE @api uniqueidentifier = CONVERT(uniqueidentifier, '$(ApiClientId)');
DECLARE @worker uniqueidentifier = CONVERT(uniqueidentifier, '$(WorkerClientId)');
IF @api = @worker THROW 50001, 'Each app needs its own managed identity.', 1;
DECLARE @apiSid varbinary(16) = CONVERT(varbinary(16), @api);
DECLARE @workerSid varbinary(16) = CONVERT(varbinary(16), @worker);
DECLARE @createUser nvarchar(256);
IF DATABASE_PRINCIPAL_ID('wt_api') IS NULL
BEGIN
  SET @createUser = N'CREATE USER [wt_api] WITH SID=' + CONVERT(varchar(34), @apiSid, 1) + N', TYPE=E';
  EXEC sys.sp_executesql @createUser;
END;
IF DATABASE_PRINCIPAL_ID('wt_worker') IS NULL
BEGIN
  SET @createUser = N'CREATE USER [wt_worker] WITH SID=' + CONVERT(varchar(34), @workerSid, 1) + N', TYPE=E';
  EXEC sys.sp_executesql @createUser;
END;
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name='wt_api' AND sid=@apiSid)
  THROW 50002, 'wt_api maps to a different identity.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name='wt_worker' AND sid=@workerSid)
  THROW 50003, 'wt_worker maps to a different identity.', 1;
GRANT SELECT, UPDATE ON dbo.WtGate TO [wt_api];
GRANT SELECT ON dbo.WtItem TO [wt_api];
GRANT SELECT, UPDATE ON dbo.WtGate TO [wt_worker];
GRANT SELECT, INSERT, UPDATE ON dbo.WtItem TO [wt_worker];
GRANT SELECT, INSERT, UPDATE ON dbo.WtCommand TO [wt_worker];
COMMIT;
