[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $SqlEndpoint,
    [Parameter(Mandatory)] [string] $ExpectedServer,
    [Parameter(Mandatory, ParameterSetName='Role')] [string] $Group,
    [Parameter(Mandatory, ParameterSetName='Empty')] [switch] $CheckEmpty
)
$ErrorActionPreference = 'Stop'
$builder = [System.Data.SqlClient.SqlConnectionStringBuilder]::new()
$builder['Data Source'] = $SqlEndpoint
$builder['User ID'] = $env:ARC_DR_SQL_USER
$builder['Password'] = $env:ARC_DR_SQL_PASSWORD
$builder['Encrypt'] = $true
$builder['Pooling'] = $false
$builder['Connect Timeout'] = 10
$connection = [System.Data.SqlClient.SqlConnection]::new($builder.ConnectionString)
try {
    $connection.Open()
    $command = $connection.CreateCommand()
    if ($CheckEmpty) {
        $command.CommandText = "SELECT CONVERT(nvarchar(128), SERVERPROPERTY('ServerName'))"
        if ([string]$command.ExecuteScalar() -ne $ExpectedServer) { throw 'Unexpected seeding target.' }
        $command.CommandText = "IF ISNULL(HAS_PERMS_BY_NAME(NULL, NULL, 'VIEW ANY DATABASE'), 0) <> 1 THROW 50003, 'Cannot see all databases', 1; SELECT COUNT(*) FROM sys.databases WHERE database_id > 4"
        @{ userDatabases = [int]$command.ExecuteScalar() } | ConvertTo-Json -Compress
        return
    }
    $command.CommandText = @'
SELECT CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')), ag.name, rs.role_desc, rs.synchronization_health_desc
FROM sys.availability_groups AS ag
JOIN sys.dm_hadr_availability_replica_states AS rs ON rs.group_id = ag.group_id
WHERE ag.is_distributed = 1 AND rs.is_local = 1 AND ag.name = @group;
'@
    [void]$command.Parameters.Add('@group', [System.Data.SqlDbType]::NVarChar, 128)
    $command.Parameters['@group'].Value = $Group
    $reader = $command.ExecuteReader()
    if (!$reader.Read() -or $reader.GetString(0) -ne $ExpectedServer) { throw "Missing distributed group on $ExpectedServer." }
    $record = @{ server = $reader.GetString(0); group = $reader.GetString(1); role = $reader.GetString(2); health = $reader.GetString(3) }
    if ($reader.Read()) { throw 'Ambiguous local replica.' }
    $record | ConvertTo-Json -Compress
}
finally { $connection.Dispose() }
