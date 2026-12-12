#Requires -RunAsAdministrator
[CmdletBinding()]
param(
    [Parameter(Mandatory)][guid]$SubscriptionId,
    [Parameter(Mandatory)][guid]$TenantId,
    [Parameter(Mandatory)][string]$ResourceGroup,
    [Parameter(Mandatory)][string]$Location,
    [Parameter(Mandatory)][string]$ApprovedComputer,
    [string]$ArcMachineName = $env:COMPUTERNAME,
    [string]$SqlDnsName = [Net.Dns]::GetHostEntry($env:COMPUTERNAME).HostName,
    [string]$InstanceName = 'MSSQLSERVER',
    [string]$WitnessFile = 'sql-witness.json'
)
$ErrorActionPreference = 'Stop'
if ($env:COMPUTERNAME -ne $ApprovedComputer) { throw 'Run on the approved Windows SQL Server.' }
$server = if ($InstanceName -eq 'MSSQLSERVER') { $SqlDnsName } else { $SqlDnsName + '\' + $InstanceName }
& (Join-Path $PSScriptRoot 'Get-SqlWitness.ps1') -Server $server -OutputFile $WitnessFile
$witness = Get-Content -LiteralPath $WitnessFile -Raw | ConvertFrom-Json
if ($witness.machineName -ne $ApprovedComputer -or $witness.instanceName -ne $InstanceName) { throw 'The local SQL instance differs from the approved host.' }
$agent = Join-Path $env:ProgramFiles 'AzureConnectedMachineAgent\azcmagent.exe'
if (-not (Test-Path -LiteralPath $agent)) { throw 'Install the Microsoft Azure Connected Machine agent on this server before enrolling it.' }
$before = & $agent show --json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect the existing Arc agent.' }
if ($before.subscriptionId) {
    if ($before.subscriptionId -ne $SubscriptionId.ToString() -or $before.tenantId -ne $TenantId.ToString() -or
        $before.resourceGroup -ne $ResourceGroup -or $before.resourceName -ne $ArcMachineName) {
        throw 'The machine already has a different Arc registration. Resolve the existing registration first.'
    }
    Write-Output 'Reusing the existing Arc registration.'
} else {
    & $agent connect --subscription-id $SubscriptionId.ToString() --tenant-id $TenantId.ToString() --resource-group $ResourceGroup --location $Location --resource-name $ArcMachineName
    if ($LASTEXITCODE -ne 0) { throw 'The Connected Machine agent did not complete onboarding.' }
}
Write-Output ('/subscriptions/{0}/resourceGroups/{1}/providers/Microsoft.HybridCompute/machines/{2}' -f $SubscriptionId,$ResourceGroup,$ArcMachineName)
