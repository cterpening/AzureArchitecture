# Run in the SharePoint Server Subscription Edition Management Shell on a domain-joined farm server.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][uri]$Site,
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9.-]+(,[0-9]+)?$')][string]$SqlListener,
    [Parameter(Mandatory)][string]$OutFile
)
$ErrorActionPreference = 'Stop'
if ((Test-Path -LiteralPath $OutFile) -or $Site.Scheme -ne 'https') { throw 'Use a new witness path and the HTTPS farm site.' }
$farm = Get-SPFarm
$nodes = @(Get-SPServer | Where-Object { $_.Status -eq 'Online' })
foreach ($role in @('WebFrontEndWithDistributedCache','ApplicationWithSearch')) {
    if (@($nodes | Where-Object Role -eq $role).Count -lt 2) { throw "Two online servers are required for $role." }
}
$content = Get-SPContentDatabase -Site $Site.AbsoluteUri
if (@($content).Count -ne 1) { throw 'Identify exactly one content database for the pilot site collection.' }
$farmConnection = New-Object System.Data.SqlClient.SqlConnectionStringBuilder $content.DatabaseConnectionString
$configured = $farmConnection.DataSource
if ($configured -ine $SqlListener) { throw "The pilot content database uses '$configured'. Supply the listener name configured in SharePoint." }
$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder.DataSource = $SqlListener
$builder.InitialCatalog = 'master'
$builder.IntegratedSecurity = $true
$builder.Encrypt = $true
$builder.TrustServerCertificate = $false
$builder.MultiSubnetFailover = $true
$conn = New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString
try {
    $conn.Open()
    $command = $conn.CreateCommand()
    $command.CommandText = @'
select convert(nvarchar(128),serverproperty('ServerName')) as primary_server,
       convert(int,serverproperty('ProductMajorVersion')) as major_version,
       db.name as content_database, sys.fn_hadr_is_primary_replica(db.name) as is_primary,
       convert(nvarchar(36),db.group_database_id) as group_database_id,
       (select count(*) from sys.dm_hadr_database_replica_states r join sys.availability_replicas a
         on r.replica_id=a.replica_id where r.group_database_id=db.group_database_id and r.is_local=0
         and a.availability_mode_desc='SYNCHRONOUS_COMMIT' and r.synchronization_state_desc='SYNCHRONIZED') as synced_secondaries
from sys.databases db where db.name=@content
'@
    $null = $command.Parameters.Add('@content',[System.Data.SqlDbType]::NVarChar,128)
    $command.Parameters['@content'].Value = $content.Name
    $table = New-Object System.Data.DataTable
    $reader = $command.ExecuteReader()
    try { $table.Load($reader) } finally { $reader.Dispose() }
    $row = $table.Rows[0]
    if ($row.major_version -ne 16 -or $row.is_primary -ne 1 -or -not $row.group_database_id -or $row.synced_secondaries -lt 1) {
        throw 'Require SQL Server 2022 primary and a synchronized synchronous-commit secondary for this content database.'
    }
    $witness = [ordered]@{ site=$Site.AbsoluteUri.TrimEnd('/'); farm_id=$farm.Id.ToString(); build=$farm.BuildVersion.ToString()
        sql_listener=$SqlListener; database=[string]$row.content_database; database_group_id=[string]$row.group_database_id
        sql_primary=[string]$row.primary_server; observed_utc=[datetime]::UtcNow.ToString('o')
        nodes=@($nodes | Select-Object Address, @{name='role';expression={$_.Role.ToString()}}) }
    [IO.File]::WriteAllText($OutFile, ($witness | ConvertTo-Json -Depth 5))
} finally { $conn.Dispose() }
