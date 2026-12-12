[CmdletBinding()]
param(
    [Parameter(Mandatory)] [ValidateSet('Initialize', 'Commit', 'Reconnect')] [string] $Phase,
    [Parameter(Mandatory)] [string] $ClientEndpoint,
    [Parameter(Mandatory)] [ValidatePattern('^[A-Za-z0-9_-]+$')] [string] $ExpectedServer,
    [Parameter(Mandatory)] [guid] $Marker,
    [switch] $TrustLocalTestCertificate
)
$ErrorActionPreference = 'Stop'
if (!$env:ARC_DR_SQL_USER -or !$env:ARC_DR_SQL_PASSWORD) {
    throw 'Set ARC_DR_SQL_USER and ARC_DR_SQL_PASSWORD for the pilot login.'
}
$builder = [System.Data.SqlClient.SqlConnectionStringBuilder]::new()
$builder['Data Source'] = $ClientEndpoint
$builder['Initial Catalog'] = if ($Phase -eq 'Initialize') { 'master' } else { 'ArcDrPilot' }
$builder['User ID'] = $env:ARC_DR_SQL_USER
$builder['Password'] = $env:ARC_DR_SQL_PASSWORD
$builder['Encrypt'] = $true
$builder['TrustServerCertificate'] = [bool]$TrustLocalTestCertificate
$builder['Pooling'] = $false
$builder['Connect Timeout'] = 10
$connection = [System.Data.SqlClient.SqlConnection]::new($builder.ConnectionString)
try {
    $connection.Open()
    $command = $connection.CreateCommand()
    $command.CommandText = "SELECT CONVERT(nvarchar(128), SERVERPROPERTY('ServerName'))"
    $server = [string]$command.ExecuteScalar()
    if ($server -ne $ExpectedServer) { throw "Connected to unexpected SQL server $server. Expected $ExpectedServer." }
    if ($Phase -eq 'Initialize') {
        $command.CommandText = "IF DB_ID(N'ArcDrPilot') IS NULL CREATE DATABASE ArcDrPilot;"
        [void]$command.ExecuteNonQuery()
        $connection.ChangeDatabase('ArcDrPilot')
        $command.CommandText = @'
IF OBJECT_ID(N'dbo.RecoveryMarkers', N'U') IS NULL
CREATE TABLE dbo.RecoveryMarkers (
    drill_id uniqueidentifier NOT NULL, phase varchar(16) NOT NULL,
    writer sysname NOT NULL, committed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (drill_id, phase)
);
'@
        [void]$command.ExecuteNonQuery()
    }
    else {
        [void]$command.Parameters.Add('@marker', [System.Data.SqlDbType]::UniqueIdentifier)
        $command.Parameters['@marker'].Value = $Marker
        [void]$command.Parameters.Add('@phase', [System.Data.SqlDbType]::VarChar, 16)
        $command.Parameters['@phase'].Value = $Phase
        $command.CommandText = @'
SET XACT_ABORT ON;
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
BEGIN TRANSACTION;
IF @phase = 'Reconnect' AND NOT EXISTS
    (SELECT 1 FROM dbo.RecoveryMarkers WITH (UPDLOCK) WHERE drill_id = @marker AND phase = 'Commit'
     AND writer <> CONVERT(sysname, SERVERPROPERTY('ServerName')))
    THROW 50001, 'Original committed marker from a different server is missing', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.RecoveryMarkers WITH (UPDLOCK) WHERE drill_id = @marker AND phase = @phase)
    INSERT dbo.RecoveryMarkers(drill_id, phase, writer)
        VALUES (@marker, @phase, CONVERT(sysname, SERVERPROPERTY('ServerName')));
IF EXISTS (SELECT 1 FROM dbo.RecoveryMarkers WHERE drill_id = @marker AND phase = @phase
           AND writer <> CONVERT(sysname, SERVERPROPERTY('ServerName')))
    THROW 50002, 'Marker belongs to another server for this phase', 1;
COMMIT TRANSACTION;
SELECT COUNT(*) FROM dbo.RecoveryMarkers WHERE drill_id = @marker;
'@
        $count = [int]$command.ExecuteScalar()
        if ($count -ne $(if ($Phase -eq 'Reconnect') { 2 } else { 1 })) { throw "Unexpected marker count $count" }
    }
    [pscustomobject]@{ phase = $Phase; endpoint = $ClientEndpoint; server = $server; marker = $Marker; rows = $count } | ConvertTo-Json -Compress
}
finally {
    $connection.Dispose()
}
