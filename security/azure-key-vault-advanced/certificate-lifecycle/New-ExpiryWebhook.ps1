param(
    [Parameter(Mandatory = $true)][string] $ResourceGroup,
    [Parameter(Mandatory = $true)][string] $AutomationAccount,
    [Parameter(Mandatory = $true)][datetime] $Expires
)
$ErrorActionPreference = 'Stop'

$hook = New-AzAutomationWebhook -ResourceGroupName $ResourceGroup -AutomationAccountName $AutomationAccount `
    -Name ("cert-expiry-" + [guid]::NewGuid().ToString('N')) -RunbookName 'renew-certificate' `
    -RunOn 'certificate-workers' -IsEnabled $true -ExpiryTime $Expires -Force
ConvertTo-SecureString $hook.WebhookURI -AsPlainText -Force
