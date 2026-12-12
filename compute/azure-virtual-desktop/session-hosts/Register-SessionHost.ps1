#Requires -RunAsAdministrator
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateScript({Test-Path -LiteralPath $_ -PathType Leaf})][string]$AgentMsi,
    [Parameter(Mandatory)][ValidateScript({Test-Path -LiteralPath $_ -PathType Leaf})][string]$BootloaderMsi,
    [Parameter(Mandatory)][SecureString]$RegistrationToken
)
$ErrorActionPreference = 'Stop'
function Install-MicrosoftAgentPackage([string]$Path, [string]$Property = '') {
    $package = (Resolve-Path -LiteralPath $Path).Path
    $signature = Get-AuthenticodeSignature -LiteralPath $package
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '(?:^|,\s*)O=Microsoft Corporation(?:,|$)') {
        throw "A valid Microsoft signature is required for $package"
    }
    $arguments = @('/i', ('"{0}"' -f $package), '/quiet', '/norestart')
    if ($Property) { $arguments += $Property }
    $installed = Start-Process msiexec.exe -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden
    if ($installed.ExitCode -notin @(0, 3010)) { throw "Installer for $package exited with $($installed.ExitCode)" }
    if ($installed.ExitCode -eq 3010) { Write-Warning 'Restart the host before validating the broker registration.' }
}

$registration = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\RDInfraAgent' -ErrorAction SilentlyContinue
if ($registration.IsRegistered -ne 1) {
    $buffer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($RegistrationToken)
    try {
        $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($buffer)
        if ($token -notmatch '^[A-Za-z0-9_.=+/-]+$') { throw 'Invalid host pool registration token format' }
        Install-MicrosoftAgentPackage $AgentMsi ('REGISTRATIONTOKEN="{0}"' -f $token)
    } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($buffer)
        $token = $null
    }
}
if (-not (Get-Service -Name RDAgentBootLoader -ErrorAction SilentlyContinue)) {
    Install-MicrosoftAgentPackage $BootloaderMsi
}
Start-Service -Name RDAgentBootLoader
Write-Output "Agent service started on $env:COMPUTERNAME. Verify this host appears as Available in the intended pool."
