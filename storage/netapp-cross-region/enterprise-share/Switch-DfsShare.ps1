#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^\\\\[^\\]+\\[^\\]+\\[^\\]+')][string]$NamespaceFolder,
    [Parameter(Mandatory)][ValidatePattern('^\\\\[^\\]+\\[^\\]+$')][string]$OldTarget,
    [Parameter(Mandatory)][ValidatePattern('^\\\\[^\\]+\\[^\\]+$')][string]$DesiredTarget,
    [Parameter(Mandatory)][ValidatePattern('^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.NetApp/netAppAccounts/[^/]+/capacityPools/[^/]+/volumes/[^/]+$')][string]$DesiredVolumeId,
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9._-]*$')][string]$MarkerFile,
    [Parameter(Mandatory)][string]$ProofFile,
    [switch]$OldWritersFenced
)
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/DfsCutover.psm1" -Force
Import-Module DFSN -ErrorAction Stop
if (-not $OldWritersFenced) { throw 'Fence old client writes, including existing SMB sessions, before requesting a referral change.' }
$volumeJson = & az netappfiles volume show --ids $DesiredVolumeId --output json --only-show-errors
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect the desired ANF volume.' }
$volume = ($volumeJson -join [Environment]::NewLine) | ConvertFrom-Json
if ($volume.id -ine $DesiredVolumeId -or 'CIFS' -notin $volume.protocolTypes) { throw 'Azure did not return the requested SMB volume.' }
$uncs = @($volume.mountTargets | Where-Object smbServerFqdn | ForEach-Object { "\\$($_.smbServerFqdn)\$($volume.creationToken)" })
if ($DesiredTarget -notin $uncs) { throw 'The desired UNC does not match the SMB server and share returned by Azure.' }
$statusJson = & az netappfiles volume replication status --ids $DesiredVolumeId --output json --only-show-errors
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect replication status.' }
$status = ($statusJson -join [Environment]::NewLine) | ConvertFrom-Json
$targets = @(Get-DfsnFolderTarget -Path $NamespaceFolder)
$changes = @(Get-DfsReferralChanges $status $OldTarget $DesiredTarget $targets)
$expected = Get-Content -LiteralPath $ProofFile -Raw | ConvertFrom-Json
Assert-ShareProof $expected (Get-ShareProof (Join-Path $DesiredTarget $MarkerFile))
# Approve both changes together. If the second write fails, rerun after investigating.
if ($changes.Count -gt 0 -and $PSCmdlet.ShouldProcess($NamespaceFolder, "Take $OldTarget offline and serve $DesiredTarget")) {
    foreach ($change in $changes) {
        Set-DfsnFolderTarget -Path $NamespaceFolder -TargetPath $change.TargetPath -State $change.State -Confirm:$false | Out-Null
    }
    $after = @(Get-DfsnFolderTarget -Path $NamespaceFolder)
    if (@(Get-DfsReferralChanges $status $OldTarget $DesiredTarget $after).Count -ne 0) { throw 'DFS target state did not converge.' }
}
$changes
