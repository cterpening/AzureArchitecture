#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/../ShareAccess.psm1" -Force
$runId = [guid]::NewGuid()
$scratch = Join-Path ([IO.Path]::GetTempPath()) "azure-files-acl-test-$runId"
$admin = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
# Distinct test SIDs. Only the current account receives FullControl.
$contributor = 'S-1-5-21-111-222-333-2002'
$reader = 'S-1-5-21-111-222-333-2003'
$file = Join-Path $scratch 'access.txt'
function Set-TestDacl([Security.AccessControl.FileSecurity]$Acl) {
    if ($PSVersionTable.PSEdition -eq 'Desktop') {
        [IO.File]::SetAccessControl($file, $Acl)
    } else {
        [IO.FileSystemAclExtensions]::SetAccessControl([IO.FileInfo]::new($file), $Acl)
    }
}
try {
    Initialize-Probe $scratch $runId $admin $contributor $reader
    Initialize-Probe $scratch $runId $admin $contributor $reader
    Test-ProbeAccess $scratch $runId Contributor
    Test-ProbeAccess $scratch $runId Contributor
    if (([IO.File]::ReadAllLines($file)).Length -ne 2) { throw 'A repeat added another writer marker.' }

    $access = [Security.AccessControl.AccessControlSections]::Access
    $originalAcl = [Security.AccessControl.FileSecurity]::new()
    $originalAcl.SetSecurityDescriptorSddlForm((Get-Acl -LiteralPath $file).GetSecurityDescriptorSddlForm($access), $access)
    try {
        $readonly = [Security.AccessControl.FileSecurity]::new()
        $readonly.SetAccessRuleProtection($true, $false)
        $readonly.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
            [Security.Principal.SecurityIdentifier]::new($admin), 'ReadAndExecute', 'Allow'))
        Set-TestDacl $readonly
        Test-ProbeAccess $scratch $runId Reader
        $readonly.SetAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
            [Security.Principal.SecurityIdentifier]::new($admin), 'ReadData', 'Deny'))
        Set-TestDacl $readonly
        Test-ProbeAccess $scratch $runId Denied
    } finally {
        Set-TestDacl $originalAcl
    }

    $rejected = $false
    try { Test-ProbeAccess $scratch $runId Denied } catch { $rejected = $_.Exception.Message -like '*succeeded*' }
    if (-not $rejected) { throw 'Accessible content passed the denial check.' }
    $missing = $false
    try { Test-ProbeAccess (Join-Path $scratch 'absent') $runId Denied } catch {
        $missing = $_.Exception.GetBaseException() -is [IO.DirectoryNotFoundException]
    }
    if (-not $missing) { throw 'A missing test folder passed the denial check.' }
} finally {
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
    if ([IO.Directory]::Exists($scratch)) { [IO.Directory]::Delete($scratch, $false) }
}
Write-Output 'Local NTFS initialization, idempotence, allowed read/write and permission-denied checks passed.'
