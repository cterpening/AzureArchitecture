#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9]{3,24}$')][string]$StorageAccount,
    [Parameter(Mandatory)][ipaddress[]]$PrivateEndpointIp,
    [Parameter(Mandatory)][guid]$RunId,
    [Parameter(Mandatory)][ValidateSet('Initialize','Reader','Contributor','Denied')][string]$Mode,
    [Parameter(Mandatory)][ValidatePattern('^S-1-5-21-\d+-\d+-\d+-\d+$')][string]$ExpectedUserSid,
    [ValidatePattern('^S-1-5-21-\d+-\d+-\d+-\d+$')][string]$AdminGroupSid,
    [ValidatePattern('^S-1-5-21-\d+-\d+-\d+-\d+$')][string]$ContributorGroupSid,
    [ValidatePattern('^S-1-5-21-\d+-\d+-\d+-\d+$')][string]$ReaderGroupSid
)
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/ShareAccess.psm1" -Force
$identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
if ($identity.User.Value -ne $ExpectedUserSid) { throw 'Use the separate Windows sign-in for the requested test identity.' }
if ($Mode -eq 'Initialize') {
    if (-not $AdminGroupSid -or -not $ContributorGroupSid -or -not $ReaderGroupSid) { throw 'Initialization requires all three AD DS group SIDs.' }
    if ($AdminGroupSid -notin $identity.Groups.Value) { throw 'The current user must belong to the ACL admin group.' }
}
$server = "$StorageAccount.file.core.windows.net"
$addresses = @(Resolve-DnsName -Name $server -Type A -DnsOnly | Where-Object Type -eq A | ForEach-Object IPAddress)
$expected = @($PrivateEndpointIp | ForEach-Object IPAddressToString)
if ($addresses.Count -eq 0 -or @($addresses | Where-Object { $_ -notin $expected }).Count -gt 0) {
    throw "DNS must resolve $server only to the specified file private endpoint address(es)."
}
if (-not (Test-NetConnection -ComputerName $server -Port 445 -InformationLevel Quiet)) { throw 'SMB port 445 is unreachable.' }
& klist.exe get "cifs/$server" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'A CIFS Kerberos ticket could not be obtained.' }
$share = "\\$server\share-sync"
$connect = [AzureFilesHybrid.Network]::Connect($share, $identity.Name)
if ($connect -eq 0) {
    $remoteUser = [System.Security.Principal.NTAccount]::new([AzureFilesHybrid.Network]::User($share))
    if ($remoteUser.Translate([System.Security.Principal.SecurityIdentifier]).Value -ne $ExpectedUserSid) {
        throw 'The SMB session is using a different identity. Use a fresh Windows sign-in.'
    }
} elseif ($Mode -ne 'Denied' -or $connect -ne 5) {
    throw [System.ComponentModel.Win32Exception]::new($connect)
}
$folder = Join-Path $share "access-check-$RunId"
if ($Mode -eq 'Initialize') {
    Initialize-Probe $folder $RunId $AdminGroupSid $ContributorGroupSid $ReaderGroupSid
} else {
    Test-ProbeAccess $folder $RunId $Mode
}
Write-Output "$Mode passed for $($identity.Name) on $server, run $RunId."
