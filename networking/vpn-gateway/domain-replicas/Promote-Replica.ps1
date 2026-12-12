# Run locally on each prepared Windows Server using an administrative PowerShell session.
#Requires -RunAsAdministrator
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$DomainName,
    [Parameter(Mandatory)][string]$SiteName,
    [Parameter(Mandatory)][string]$SourceController,
    [Parameter(Mandatory)][PSCredential]$JoinCredential,
    [Parameter(Mandatory)][SecureString]$RestoreModePassword,
    [Parameter(Mandatory)][ValidatePattern('^[D-Z]$')][string]$DirectoryDrive,
    [Parameter(Mandatory)][string]$ExpectedDiskUniqueId
)
$ErrorActionPreference = 'Stop'
$computer = Get-CimInstance Win32_ComputerSystem
if ($computer.DomainRole -ge 4) {
    $dc = Get-ADDomainController -Identity $env:COMPUTERNAME
    if ($dc.Domain -ne $DomainName -or $dc.Site -ne $SiteName) {
        throw 'Existing domain controller belongs to a different domain or site.'
    }
    $dc | Select-Object HostName, Domain, Site, IsGlobalCatalog
    return
}
$partition = Get-Partition -DriveLetter $DirectoryDrive
$disk = Get-Disk -Number $partition.DiskNumber
if ($disk.IsBoot -or $disk.IsSystem -or $disk.UniqueId -ne $ExpectedDiskUniqueId) {
    throw 'The selected drive must be the prepared NTDS data disk with the supplied unique ID.'
}
if ((Get-Volume -DriveLetter $DirectoryDrive).FileSystem -ne 'NTFS') {
    throw 'Prepare the attached directory data disk as NTFS before promotion.'
}
$roles = Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
if (-not $roles.Success) { throw 'Unable to install AD DS.' }
Resolve-DnsName -Type SRV "_ldap._tcp.dc._msdcs.$DomainName" -DnsOnly | Out-Null
Get-ADReplicationSite -Identity $SiteName -Server $SourceController -Credential $JoinCredential | Out-Null
$root = "$DirectoryDrive`:\"
$promotion = @{
    DomainName = $DomainName
    SiteName = $SiteName
    ReplicationSourceDC = $SourceController
    Credential = $JoinCredential
    SafeModeAdministratorPassword = $RestoreModePassword
    InstallDns = $true
    NoGlobalCatalog = $false
    DatabasePath = Join-Path $root 'NTDS'
    LogPath = Join-Path $root 'NTDS-Logs'
    SysvolPath = Join-Path $root 'SYSVOL'
}
Test-ADDSDomainControllerInstallation @promotion -ErrorAction Stop | Out-Null
Install-ADDSDomainController @promotion -NoRebootOnCompletion -Force
Write-Output 'Promotion completed. Restart this server, verify replication and DNS, then continue with the next replica.'
