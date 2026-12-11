param([object] $WebhookData)
$ErrorActionPreference = 'Stop'
$Worker = Get-AutomationVariable -Name 'certificate-lifecycle-worker'
$Configuration = Get-AutomationVariable -Name 'certificate-lifecycle-config'
if ($WebhookData) {
    $cfg = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Configuration)) | ConvertFrom-Json
    $events = @($WebhookData.RequestBody | ConvertFrom-Json)
    $matched = @($events | Where-Object {
        $_.eventType -eq 'Microsoft.KeyVault.CertificateNearExpiry' -and
        $_.data.ObjectName -eq $cfg.certificateName -and
        $_.topic -eq $cfg.vaultId
    })
    if ($matched.Count -eq 0) { return }
}
Disable-AzContextAutosave -Scope Process | Out-Null
Connect-AzAccount -Identity | Out-Null
$access = (Get-AzAccessToken -ResourceUrl 'https://vault.azure.net').Token
$env:CERTLC_TOKEN = if ($access -is [securestring]) {
    [System.Net.NetworkCredential]::new('', $access).Password
} else {
    $access
}
$env:CERTLC_CONFIGURATION = $Configuration
$workerFile = Join-Path ([System.IO.Path]::GetTempPath()) ("certlc-" + [guid]::NewGuid() + ".py")
try {
    [System.IO.File]::WriteAllBytes($workerFile, [Convert]::FromBase64String($Worker))
    & python.exe $workerFile
    if ($LASTEXITCODE -ne 0) { throw "The certificate renewal worker exited with code $LASTEXITCODE." }
} finally {
    Remove-Item Env:CERTLC_TOKEN, Env:CERTLC_CONFIGURATION -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $workerFile) { Remove-Item -LiteralPath $workerFile }
}
