$ErrorActionPreference = 'Stop'
$configure = Join-Path $PSScriptRoot '../dns/configure-windows-forwarder.ps1'
$fixtureState = @{ currentZone = $null; added = 0 }
function Get-DnsServerZone($ComputerName, $Name, $ErrorAction) { $fixtureState.currentZone }
function Add-DnsServerConditionalForwarderZone($ComputerName, $Name, $MasterServers, $ErrorAction) {
    if ($ComputerName -ne 'fixture' -or $Name -ne 'azurewebsites.net') { throw 'Wrong target DNS server or zone' }
    $fixtureState.currentZone = [pscustomobject]@{ ZoneName = $Name; ZoneType = 'Forwarder'; MasterServers = @($MasterServers) }
    $fixtureState.added++
}
& $configure -DnsServer fixture -ResolverIp '10.1.1.4' -WhatIf
if ($fixtureState.added) { throw 'Preview wrote the zone' }
& $configure -DnsServer fixture -ResolverIp '10.1.1.4'
& $configure -DnsServer fixture -ResolverIp '10.1.1.4'
if ($fixtureState.added -ne 1) { throw 'Expected a single forwarder creation' }
foreach ($zoneType in @('Forwarder','Primary')) {
    $fixtureState.currentZone.ZoneType = $zoneType
    $rejected = $false
    try { & $configure -DnsServer fixture -ResolverIp '10.1.1.6' }
    catch { $rejected = $_.Exception.Message -match 'review' }
    if (!$rejected -or $fixtureState.added -ne 1) { throw 'Conflicting DNS configuration was accepted' }
}
Write-Output 'Verified DNS forwarder preview, creation, replay and conflicting-zone handling.'
