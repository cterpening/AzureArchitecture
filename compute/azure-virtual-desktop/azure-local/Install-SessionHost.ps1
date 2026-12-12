[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$DeploymentJson,
    [Parameter(Mandatory)][string]$InventoryJson,
    [Parameter(Mandatory)][string]$Fqdn,
    [Parameter(Mandatory)][ValidateScript({Test-Path -LiteralPath $_ -PathType Leaf})][string]$AgentMsi,
    [Parameter(Mandatory)][ValidateScript({Test-Path -LiteralPath $_ -PathType Leaf})][string]$BootloaderMsi,
    [int]$TimeoutMinutes = 20
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Broker.psm1') -Force
$config = Get-Content -LiteralPath $DeploymentJson -Raw | ConvertFrom-Json
$inventory = Get-Content -LiteralPath $InventoryJson -Raw | ConvertFrom-Json
$checked = Get-LocalEnrollment $config $inventory $Fqdn
$session = New-PSSession -ComputerName $Fqdn -UseSSL -Authentication Kerberos
try {
    $destination = Invoke-Command -Session $session -ScriptBlock {
        param($expected, $domain, $share)
        if ($env:COMPUTERNAME -ne $expected.Split('.')[0]) { throw 'Unexpected guest computer name' }
        $local = Get-CimInstance Win32_ComputerSystem
        if (-not $local.PartOfDomain -or $local.Domain -ne $domain) { throw 'The guest is not joined to the indicated AD domain.' }
        if ($share -notmatch '^\\\\[^\\;,"]+\\[^\\;,"]+$') { throw 'Enter a dedicated FSLogix SMB share.' }
        if (-not (Get-Service himds -ErrorAction SilentlyContinue) -or -not (Get-Service frxsvc -ErrorAction SilentlyContinue)) {
            throw 'The Azure Connected Machine and FSLogix agents are required on this guest.'
        }
        $folder = Join-Path $env:ProgramFiles 'AvdPilot'
        [IO.Directory]::CreateDirectory($folder).FullName
    } -ArgumentList $Fqdn,$inventory.domainName,$inventory.profileShare
    foreach ($source in @($AgentMsi, $BootloaderMsi, (Join-Path $PSScriptRoot '../session-hosts/Register-SessionHost.ps1'),
                          (Join-Path $PSScriptRoot 'ProfilePad.cs'), (Join-Path $PSScriptRoot 'Set-LocalProfile.ps1'))) {
        Copy-Item -LiteralPath $source -Destination $destination -ToSession $session -Force
    }
    $token = if ($checked.BrokerStatus -ne 'Available') { Get-ShortRegistrationToken $config.poolId }
    Invoke-Command -Session $session -ScriptBlock {
        param($folder, $share, $agent, $loader, $registration)
        & (Join-Path $folder 'Set-LocalProfile.ps1') -Share $share
        $csc = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
        $source = Join-Path $folder 'ProfilePad.cs'
        $exe = Join-Path $folder 'ProfilePad.exe'
        $receipt = Join-Path $folder 'ProfilePad.source.sha256'
        $digest = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
        if (-not (Test-Path -LiteralPath $exe) -or -not (Test-Path -LiteralPath $receipt) -or [IO.File]::ReadAllText($receipt) -ne $digest) {
            $temporary = Join-Path $folder ('ProfilePad-' + [guid]::NewGuid().ToString('N') + '.exe')
            try {
                & $csc /nologo /target:winexe "/out:$temporary" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll $source
                if ($LASTEXITCODE -ne 0) { throw 'Profile Pad compilation failed.' }
                if ([IO.File]::Exists($exe)) { [IO.File]::Replace($temporary, $exe, $null) }
                else { [IO.File]::Move($temporary, $exe) }
                [IO.File]::WriteAllText($receipt, $digest)
            } finally { if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) } }
        }
        if ($registration) {
            & (Join-Path $folder 'Register-SessionHost.ps1') -AgentMsi (Join-Path $folder $agent) -BootloaderMsi (Join-Path $folder $loader) -RegistrationToken $registration
        }
    } -ArgumentList $destination,$inventory.profileShare,(Split-Path -Leaf $AgentMsi),(Split-Path -Leaf $BootloaderMsi),$token
} finally {
    Remove-PSSession $session
}
$limit = [DateTimeOffset]::UtcNow.AddMinutes($TimeoutMinutes)
do {
    $checked = Get-LocalEnrollment $config $inventory $Fqdn
    if ($checked.BrokerStatus -eq 'Available') { $checked; return }
    if ([DateTimeOffset]::UtcNow -ge $limit) { throw "Timed out waiting for $Fqdn to become Available in the Azure Local host pool." }
    Start-Sleep -Seconds 10
} while ($true)
