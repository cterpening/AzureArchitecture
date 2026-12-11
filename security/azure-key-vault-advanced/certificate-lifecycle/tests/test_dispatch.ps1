$ErrorActionPreference = 'Stop'
$counts = @{ signins = 0 }
$config = @{
    certificateName = 'portal-tls'
    vaultId = '/subscriptions/s/resourceGroups/r/providers/Microsoft.KeyVault/vaults/cert'
}
function Get-AutomationVariable([string] $Name) {
    if ($Name -eq 'certificate-lifecycle-worker') {
        $contents = "import os; print('dispatched' if os.environ.get('CERTLC_TOKEN') == 'loopback' else 'missing')"
    } else {
        $contents = $config | ConvertTo-Json -Compress
    }
    return [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($contents))
}
function Disable-AzContextAutosave([string]$Scope) {}
function Connect-AzAccount([switch]$Identity) { $counts.signins++ }
function Get-AzAccessToken([string]$ResourceUrl) { return @{ Token = 'loopback' } }
function Send-TestEvent([string]$Name, [string]$Source) {
    $item = @{ eventType = 'Microsoft.KeyVault.CertificateNearExpiry'; topic = $Source; data = @{ ObjectName = $Name } }
    $data = @{ RequestBody = ConvertTo-Json -InputObject @($item) -Compress }
    & (Join-Path $PSScriptRoot '../Invoke-CertificateLifecycle.ps1') -WebhookData $data
}
Send-TestEvent 'different-tls' $config.vaultId
Send-TestEvent 'portal-tls' 'unrelated-vault'
if ($counts.signins -ne 0) { throw 'An unrelated event started the runner.' }
$result = Send-TestEvent 'portal-tls' $config.vaultId
if ($counts.signins -ne 1 -or $result -ne 'dispatched') { throw 'The certificate event did not start the runner.' }
if (Test-Path Env:CERTLC_TOKEN) { throw 'Token was retained by the launcher.' }
$result = & (Join-Path $PSScriptRoot '../Invoke-CertificateLifecycle.ps1')
if ($counts.signins -ne 2 -or $result -ne 'dispatched') { throw 'Scheduled reconciliation did not start.' }
Write-Output 'Expiry filtering, scheduled dispatch and transient credential cleanup passed.'
