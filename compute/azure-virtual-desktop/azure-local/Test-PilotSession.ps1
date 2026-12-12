[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$DeploymentJson,
    [Parameter(Mandatory)][string]$InventoryJson,
    [Parameter(Mandatory)][string]$Fqdn,
    [Parameter(Mandatory)][string]$UserPrincipalName,
    [Parameter(Mandatory)][ValidatePattern('^[A-Fa-f0-9]{64}$')][string]$ExpectedDigest
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Broker.psm1') -Force
$config = Get-Content $DeploymentJson -Raw | ConvertFrom-Json
$inventory = Get-Content $InventoryJson -Raw | ConvertFrom-Json
$hostCheck = Get-LocalEnrollment $config $inventory $Fqdn
if ($hostCheck.BrokerStatus -ne 'Available') { throw 'The authorized Azure Local host is not Available in AVD.' }
$base = $config.poolId + '/sessionHosts/' + [uri]::EscapeDataString($Fqdn) + '/userSessions'
$page = Invoke-AzRestMethod -Method GET -Path ($base + '?api-version=2024-04-03') -ErrorAction Stop
$matching = @()
while ($true) {
    if ($page.StatusCode -ne 200) { throw 'Unable to read the broker sessions on this host.' }
    $data = $page.Content | ConvertFrom-Json
    $matching += @($data.value | Where-Object { $_.properties.userPrincipalName -eq $UserPrincipalName -and $_.properties.sessionState -eq 'Active' })
    if (-not $data.nextLink) { break }
    $next = [uri]$data.nextLink
    if ($next.Scheme -ne 'https' -or $next.Host -ne 'management.azure.com' -or $next.AbsolutePath -ne $base) { throw 'Unexpected broker sessions next page.' }
    $page = Invoke-AzRestMethod -Method GET -Uri $next.AbsoluteUri
}
if ($matching.Count -ne 1) { throw 'Expected one active pilot session on this host. Open Profile Pad from Windows App first.' }
$sessionId = [int]($matching[0].name.Split('/')[-1])
$proof = Invoke-Command -ComputerName $Fqdn -UseSSL -Authentication Kerberos -ScriptBlock {
    param([int]$id, [string]$share, [string]$hash)
    $apps = @(Get-CimInstance Win32_Process -Filter "Name = 'ProfilePad.exe'" | Where-Object {
        $_.SessionId -eq $id -and $_.ExecutablePath -eq 'C:\Program Files\AvdPilot\ProfilePad.exe'
    })
    if (-not $apps) { throw 'The published executable is not running in this broker session.' }
    $sid = (Invoke-CimMethod -InputObject $apps[0] -MethodName GetOwnerSid).Sid
    $sessionKey = Get-ItemProperty -LiteralPath ("HKLM:\SOFTWARE\FSLogix\Profiles\Sessions\" + $sid)
    if ($sessionKey.Status -ne 0 -or $sessionKey.Error -gt 0) { throw 'FSLogix did not attach a healthy profile for this user.' }
    $settings = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\FSLogix\Profiles'
    if ($settings.CCDLocations -or $share -notin @($settings.VHDLocations)) { throw 'The attached profile provider configuration differs from the pilot.' }
    $userProfile = Get-CimInstance Win32_UserProfile -Filter "SID = '$sid'"
    $file = Join-Path $userProfile.LocalPath 'AppData\Roaming\AvdPilot\profile-note.txt'
    $digest = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    if ($digest -ne $hash) { throw 'The published app note does not match the expected SHA-256.' }
    [pscustomobject]@{Guest=$env:COMPUTERNAME; Process=$apps[0].ExecutablePath; UserSid=$sid; SessionId=$id; ProfileShare=$share; SHA256=$digest}
} -ArgumentList $sessionId,$inventory.profileShare,$ExpectedDigest
[pscustomobject]@{ArcMachineId=$hostCheck.ArcMachineId; PoolId=$hostCheck.PoolId; BrokerStatus=$hostCheck.BrokerStatus; User=$UserPrincipalName; Evidence=$proof} | ConvertTo-Json -Depth 5
