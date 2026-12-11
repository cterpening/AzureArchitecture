#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/../DfsCutover.psm1" -Force
$current = '\\east.example.org\enterprise-primary'
$target = '\\west.example.org\enterprise-secondary'
$pair = @([pscustomobject]@{TargetPath=$current; State='Online'}, [pscustomobject]@{TargetPath=$target; State='Offline'})
$ready = [pscustomobject]@{mirrorState='Broken'; relationshipStatus='Idle'}
$actions = @(Get-DfsReferralChanges $ready $current $target $pair)
if ($actions.Count -ne 2 -or $actions[0].TargetPath -ne $current -or $actions[0].State -ne 'Offline' -or
    $actions[1].TargetPath -ne $target -or $actions[1].State -ne 'Online') { throw 'Unsafe cutover sequence.' }
foreach ($bad in @(@('Uninitialized','Idle'), @('Mirrored','Idle'), @('Broken','Transferring'))) {
    $blocked = $false
    try { Get-DfsReferralChanges ([pscustomobject]@{mirrorState=$bad[0]; relationshipStatus=$bad[1]}) $current $target $pair } catch { $blocked = $true }
    if (-not $blocked) { throw 'Unsafe replica accepted.' }
}
$pair[0].State = 'Offline'
if (@(Get-DfsReferralChanges $ready $current $target $pair).Count -ne 1) { throw 'Partial referral change could not resume.' }
$pair[1].State = 'Online'
if (@(Get-DfsReferralChanges $ready $current $target $pair).Count -ne 0) { throw 'Repeated cutover should already be complete.' }
if (@(Get-DfsReferralChanges $ready $target $current $pair).Count -ne 2) { throw 'Reverse cutover should flip both targets.' }
$testFile = [IO.Path]::GetTempFileName()
try {
    [IO.File]::WriteAllText($testFile, 'recovery marker')
    $proof = Get-ShareProof $testFile
    Assert-ShareProof $proof (Get-ShareProof $testFile)
    foreach ($change in @('sha256','sddl')) {
        $altered = $proof.PSObject.Copy()
        $altered.$change = 'changed'
        $blocked = $false
        try { Assert-ShareProof $proof $altered } catch { $blocked = $true }
        if (-not $blocked) { throw "Mismatch in $change was accepted." }
    }
} finally { [IO.File]::Delete($testFile) }
Write-Output 'Cutover, recovery, retry, mirror-state and content/ACL evidence checks passed.'
