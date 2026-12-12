SET NOCOUNT ON;
SELECT
    CONVERT(nvarchar(128), SERVERPROPERTY('MachineName')) AS machineName,
    COALESCE(CONVERT(nvarchar(128), SERVERPROPERTY('InstanceName')), N'MSSQLSERVER') AS instanceName,
    CONVERT(nvarchar(128), SERVERPROPERTY('ProductVersion')) AS productVersion,
    CONVERT(nvarchar(128), SERVERPROPERTY('Edition')) AS edition;
