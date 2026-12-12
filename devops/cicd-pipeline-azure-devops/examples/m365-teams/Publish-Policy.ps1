#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $ArtifactDirectory,
    [Parameter(Mandatory)][ValidateSet('Forward','Rollback')][string] $Direction,
    [Parameter(Mandatory)][string] $VaultName,
    [Parameter(Mandatory)][string] $SecretName,
    [Parameter(Mandatory)][guid] $ApplicationId,
    [Parameter(Mandatory)][guid] $TenantId,
    [Parameter(Mandatory)][ValidatePattern('^[a-fA-F0-9]{40}$')][string] $CertificateThumbprint
)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -ne 'Desktop') { throw 'Run this step in Windows PowerShell 5.1.' }
if ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne 'S-1-5-18') {
    throw 'Run the disposable deployment agent under LocalSystem so Teams and the DSC Local Configuration Manager share its user certificate store.'
}
. (Join-Path $PSScriptRoot Promotion.ps1)
. (Join-Path $PSScriptRoot PolicyConfiguration.ps1)
$changePath = Join-Path $ArtifactDirectory 'change.json'
$digest = (Get-FileHash -Algorithm SHA256 -LiteralPath $changePath).Hash
if ($digest -cne (Get-Content -LiteralPath (Join-Path $ArtifactDirectory 'sha256.txt') -Raw).Trim()) {
    throw 'Configuration differs from the validated pipeline artifact.'
}
$change = Read-PilotChange $changePath
$thumb = $CertificateThumbprint.ToUpperInvariant()
$storePath = "Cert:\CurrentUser\My\$thumb"
if (Test-Path -LiteralPath $storePath) { throw 'Use a clean disposable Windows agent for this certificate.' }
$compiled = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$imported = $false
$cert = $null
try {
    # Read the backing secret for an exportable Key Vault PFX certificate, using the connected environment principal.
    $encoded = Get-AzKeyVaultSecret -VaultName $VaultName -Name $SecretName -AsPlainText
    $bytes = [Convert]::FromBase64String($encoded)
    $encoded = $null
    try {
        $check = [Security.Cryptography.X509Certificates.X509Certificate2]::new(
            $bytes, '', [Security.Cryptography.X509Certificates.X509KeyStorageFlags]::EphemeralKeySet)
        try {
            if ($check.Thumbprint -ne $thumb -or -not $check.HasPrivateKey) { throw 'Unexpected deployment certificate.' }
        } finally { $check.Dispose() }
        $flags = [Security.Cryptography.X509Certificates.X509KeyStorageFlags]'UserKeySet,PersistKeySet'
        $cert = [Security.Cryptography.X509Certificates.X509Certificate2]::new($bytes, '', $flags)
    } finally { [Array]::Clear($bytes, 0, $bytes.Length) }
    $store = New-Object Security.Cryptography.X509Certificates.X509Store 'My','CurrentUser'
    try {
        $store.Open('ReadWrite')
        $store.Add($cert)
        $imported = $true
    } finally { $store.Close() }

    $auth = @{ ApplicationId = $ApplicationId.ToString(); TenantId = $TenantId.ToString(); CertificateThumbprint = $thumb }
    $lookup = @{ Identity = $change.identity; Ensure = 'Present' } + $auth
    $module = @{ ModuleName = 'Microsoft365DSC'; RequiredVersion = '2.26.1202.1' }
    $read = { Invoke-DscResource -Method Get -ModuleName $module -Name TeamsMessagingPolicy -Property $lookup }
    $apply = {
        param($target)
        PilotPolicy -PolicyName $change.identity -AllowGiphy $target.AllowGiphy -AllowStickers $target.AllowStickers @auth -OutputPath $compiled | Out-Null
        Start-DscConfiguration -Path $compiled -Wait -Force -ErrorAction Stop
    }
    $result = Invoke-PilotChange -Change $change -Direction $Direction -Read $read -Apply $apply
    [pscustomobject]@{ Policy = $change.identity; Direction = $Direction; Result = $result; ConfigSha256 = $digest } |
        ConvertTo-Json -Compress
} finally {
    if ($imported) { Remove-Item -LiteralPath $storePath -DeleteKey -Force }
    if ($cert) { $cert.Dispose() }
    if (Test-Path -LiteralPath $compiled) {
        # DSC emits one localhost MOF in this newly allocated directory.
        $mof = Join-Path $compiled 'localhost.mof'
        if (Test-Path -LiteralPath $mof) { Remove-Item -LiteralPath $mof -Force }
        if (-not (Get-ChildItem -Force -LiteralPath $compiled)) { Remove-Item -LiteralPath $compiled }
    }
}
