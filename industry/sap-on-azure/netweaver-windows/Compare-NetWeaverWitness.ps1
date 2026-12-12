[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Before,
    [Parameter(Mandatory)][string]$After,
    [ValidateSet('ASCS','SQL','Both')][string]$Transition = 'Both'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Witness.ps1')
$a = Get-Content -LiteralPath $Before -Raw | ConvertFrom-Json
$b = Get-Content -LiteralPath $After -Raw | ConvertFrom-Json
foreach ($field in @('sid','cluster','profile','sha256')) {
    if (!$a.$field -or $a.$field -ine $b.$field) { throw "SAP identity or shared profile changed at $field." }
}
if ($a.sha256 -notmatch '^[a-f0-9]{64}$' -or [datetimeoffset]$b.captured -le [datetimeoffset]$a.captured) { throw 'Invalid digest or capture order.' }
foreach ($field in @('group_id','database_id','database','listener')) {
    if (!$a.sql.$field -or $a.sql.$field -ine $b.sql.$field) { throw "SQL identity changed at $field." }
}
foreach ($group in @('ascs','ers')) {
    if (!$a.$group.group -or $a.$group.group -ine $b.$group.group -or !$a.$group.owner -or !$b.$group.owner) { throw 'Unexpected WSFC group.' }
}
$oldInstances = @($a.instances | ForEach-Object { "$($_.host)/$($_.number)/$($_.feature)" } | Sort-Object)
$newInstances = @($b.instances | ForEach-Object { "$($_.host)/$($_.number)/$($_.feature)" } | Sort-Object)
Assert-SapApplicationPair $a.instances
Assert-SapApplicationPair $b.instances
if ($oldInstances.Count -lt 4 -or @(Compare-Object $oldInstances $newInstances).Count) { throw 'SAP instance discovery changed.' }
if ($Transition -in @('ASCS','Both') -and $a.ascs.owner -ieq $b.ascs.owner) { throw 'ASCS did not change cluster owner.' }
if ($Transition -in @('SQL','Both') -and
    (!$a.sql.primary -or !$a.sql.secondary -or $a.sql.primary -ieq $a.sql.secondary -or
     $a.sql.primary -ine $b.sql.secondary -or $a.sql.secondary -ine $b.sql.primary)) { throw 'SQL AG replicas did not reverse roles.' }
if ($a.ascs.owner -ieq $a.ers.owner -or $b.ascs.owner -ieq $b.ers.owner) { throw 'ASCS and ERS must occupy separate nodes in both recovery witnesses.' }
[pscustomobject]@{ sid=$a.sid; transition=$Transition; ascs_owner=$b.ascs.owner; sql_primary=$b.sql.primary
    profile_sha256=$b.sha256; seconds_between_captures=([datetimeoffset]$b.captured-[datetimeoffset]$a.captured).TotalSeconds }
