# Run on the approved domain-joined management host after each planned role transition.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$SiteFile,
    [Parameter(Mandatory)][string]$SapControl,
    [Parameter(Mandatory)][string]$OutFile
)
$ErrorActionPreference = 'Stop'
$site = Get-Content -LiteralPath $SiteFile -Raw | ConvertFrom-Json
if ($site.sid -cnotmatch '^[A-Z][A-Z0-9]{2}$' -or $site.profileFile -notlike '\\*' -or
    [IO.Path]::GetFileName($site.profileFile) -ine 'DEFAULT.PFL') {
    throw 'Supply the SID and the UNC path to its shared DEFAULT.PFL.'
}
$instances = @($site.instances)
if (@($site.clusterNodes | Sort-Object -Unique).Count -ne 2 -or
    @($site.sqlNodes | Sort-Object -Unique).Count -ne 2 -or
    !$site.ascsGroup -or !$site.ersGroup -or $site.ascsGroup -ieq $site.ersGroup -or
    @($instances | Where-Object feature -eq 'MESSAGESERVER').Count -ne 1 -or
    @($instances | Where-Object feature -eq 'ENQREP').Count -ne 1 -or
    @($instances | Where-Object feature -eq 'ABAP' | Select-Object -ExpandProperty hostname -Unique).Count -lt 2) {
    throw 'Supply two cluster and SQL nodes, separate WSFC groups, both central instances and two SAP application hosts.'
}
$profile = [IO.File]::ReadAllBytes($site.profileFile)
. (Join-Path $PSScriptRoot 'Witness.ps1')
$digest = Get-SapProfileDigest $profile $site.sid

$roles = foreach ($role in @($site.ascsGroup, $site.ersGroup)) {
    $group = Get-ClusterGroup -Cluster $site.cluster -Name $role -ErrorAction Stop
    if ($group.State -ne 'Online' -or $group.OwnerNode.Name -notin $site.clusterNodes) { throw "Unexpected cluster owner or state for $role" }
    [ordered]@{ group = $group.Name; owner = $group.OwnerNode.Name }
}
$ascs = @($site.instances | Where-Object feature -eq 'MESSAGESERVER')
if ($ascs.Count -ne 1 -or $ascs[0].number -notmatch '^\d{2}$') { throw 'Specify the discovery instance number as two digits.' }
$listing = @(& $SapControl -host $site.discoveryHost -nr $ascs[0].number -prot NI_HTTPS -function GetSystemInstanceList)
if ($LASTEXITCODE -ne 0) { throw "SAPControl discovery returned $LASTEXITCODE." }
$instances = @(Get-SapInstances $listing $site.instances)

$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder.DataSource = $site.sqlListener
$builder.InitialCatalog = $site.database
$builder.IntegratedSecurity = $true
$builder.Encrypt = $true
$builder.TrustServerCertificate = $false
$builder.MultiSubnetFailover = $true
$connection = New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString
try {
    $connection.Open()
    $command = $connection.CreateCommand()
    $command.CommandText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'read-primary.sql'))
    $null = $command.Parameters.Add('@listener', [Data.SqlDbType]::NVarChar, 63)
    $command.Parameters['@listener'].Value = ($site.sqlListener -split '\.')[0]
    $table = New-Object System.Data.DataTable
    $table.Load($command.ExecuteReader())
    if ($table.Rows.Count -ne 1) { throw 'Expected one synchronized partner returned by the configured SQL AG listener.' }
    $row = $table.Rows[0]
    $pair = @([string]$row.primary_server, [string]$row.secondary_server)
    if (@(Compare-Object ($pair | Sort-Object) ($site.sqlNodes | Sort-Object)).Count) { throw 'Unexpected SQL replica set.' }
    $sql = [ordered]@{ database = $site.database; listener = $site.sqlListener; group_id = [string]$row.group_id
        database_id = [string]$row.database_id; primary = $pair[0]; secondary = $pair[1] }
} finally { $connection.Dispose() }

$receipt = [ordered]@{ captured = [datetime]::UtcNow.ToString('o'); sid = $site.sid; cluster = $site.cluster
    ascs = $roles[0]; ers = $roles[1]; instances = @($instances); profile = $site.profileFile; sha256 = $digest; sql = $sql }
$bytes = [Text.Encoding]::UTF8.GetBytes(($receipt | ConvertTo-Json -Depth 6))
$stream = [IO.File]::Open($OutFile, 'CreateNew', 'Write', 'None')
try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
