Set-StrictMode -Version Latest

function Get-ShareProof {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$File)
    $item = Get-Item -LiteralPath $File -ErrorAction Stop
    if ($item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Select a regular, quiesced test file.'
    }
    $acl = Get-Acl -LiteralPath $item.FullName -ErrorAction Stop
    $section = [Security.AccessControl.AccessControlSections]'Owner,Group,Access'
    [pscustomobject]@{
        sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $item.FullName).Hash
        bytes  = $item.Length
        sddl   = $acl.GetSecurityDescriptorSddlForm($section)
    }
}

function Assert-ShareProof {
    param($Expected, $Observed)
    if ($Expected.sha256 -notmatch '^[a-fA-F0-9]{64}$' -or -not $Expected.sddl -or
        $Expected.sha256 -ne $Observed.sha256 -or $Expected.bytes -ne $Observed.bytes -or
        $Expected.sddl -cne $Observed.sddl) {
        throw 'Replicated file content, length, owner, group or ACL differs from the recovery point.'
    }
}

function Get-DfsReferralChanges {
    [CmdletBinding()]
    param($Status, [string]$OldTarget, [string]$DesiredTarget, [array]$Targets)
    if ($Status.mirrorState -ne 'Broken' -or $Status.relationshipStatus -ne 'Idle') {
        throw 'The Azure replica must report Broken and Idle before serving clients.'
    }
    if ($OldTarget -ieq $DesiredTarget -or $Targets.Count -ne 2 -or
        $OldTarget -notin $Targets.TargetPath -or $DesiredTarget -notin $Targets.TargetPath) {
        throw 'The namespace folder must contain exactly the specified pair of distinct SMB targets.'
    }
    $old = $Targets | Where-Object TargetPath -eq $OldTarget
    $desired = $Targets | Where-Object TargetPath -eq $DesiredTarget
    if ($old.State -notin 'Online','Offline' -or $desired.State -notin 'Online','Offline') {
        throw 'DFS reported an unrecognized target state.'
    }
    if ($old.State -ne 'Offline') { [pscustomobject]@{ TargetPath = $OldTarget; State = 'Offline' } }
    if ($desired.State -ne 'Online') { [pscustomobject]@{ TargetPath = $DesiredTarget; State = 'Online' } }
}

Export-ModuleMember -Function Get-ShareProof, Assert-ShareProof, Get-DfsReferralChanges
