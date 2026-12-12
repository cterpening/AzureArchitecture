# Run on the approved domain-joined management host after each planned role transition.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$SiteFile,
    [Parameter(Mandatory)][string]$SapControl,
    [Parameter(Mandatory)][string]$OutFile
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Witness.ps1')
$site = Get-Content -LiteralPath $SiteFile -Raw | ConvertFrom-Json
if ($site.sid -cnotmatch '^[A-Z][A-Z0-9]{2}$' -or $site.profileFile -notlike '\\*' -or
    [IO.Path]::GetFileName($site.profileFile) -ine 'DEFAULT.PFL') {
    throw 'Supply the SID and the UNC path to its shared DEFAULT.PFL.'
}
$instances = @($site.instances)
if (@($site.clusterNodes).Count -ne 2 -or @($site.sqlNodes).Count -ne 2 -or
    !$site.ascsGroup -or !$site.ersGroup -or $site.ascsGroup -ieq $site.ersGroup -or
    @($instances | Where-Object feature -eq 'MESSAGESERVER').Count -ne 1 -or
    @($instances | Where-Object feature -eq 'ENQREP').Count -ne 1) {
    throw 'Supply two cluster and SQL nodes, separate WSFC groups, both central instances and two SAP application hosts.'
}
Assert-DistinctSapHosts $site.clusterNodes 'WSFC'
Assert-DistinctSapHosts $site.sqlNodes 'SQL AG'
$profile = [IO.File]::ReadAllBytes($site.profileFile)
$digest = Get-SapProfileDigest $profile $site.sid

$roles = foreach ($role in @($site.ascsGroup, $site.ersGroup)) {
    $group = Get-ClusterGroup -Cluster $site.cluster -Name $role -ErrorAction Stop
    if ($group.State -ne 'Online' -or $group.OwnerNode.Name -notin $site.clusterNodes) { throw "Unexpected cluster owner or state for $role" }
    [ordered]@{ group = $group.Name; owner = $group.OwnerNode.Name }
}
if ($roles[0].owner -ieq $roles[1].owner) { throw 'Restore ASCS and ERS to separate nodes before capturing the witness.' }
$ascs = @($site.instances | Where-Object feature -eq 'MESSAGESERVER')
if ($ascs.Count -ne 1 -or $ascs[0].number -notmatch '^\d{2}$') { throw 'Specify the discovery instance number as two digits.' }
$listing = @(& $SapControl -host $site.discoveryHost -nr $ascs[0].number -prot NI_HTTPS -function GetSystemInstanceList)
if ($LASTEXITCODE -ne 0) { throw "SAPControl discovery returned $LASTEXITCODE." }
$instances = @(Get-SapInstances $listing $site.instances)

$connection = & (Join-Path $PSScriptRoot '../../../scripts/New-SqlWitnessConnection.ps1') -Listener $site.sqlListener -Database $site.database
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
