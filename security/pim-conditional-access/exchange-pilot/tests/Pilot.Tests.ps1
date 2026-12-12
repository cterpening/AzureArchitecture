param([Parameter(Mandatory)][string]$Directory)
$ErrorActionPreference = 'Stop'
$pilotDir = Split-Path $PSScriptRoot -Parent
$tenant = [Guid]::NewGuid()
$lookup = @{}
$writes = [Collections.Generic.List[string]]::new()
$events = @{}
function Get-MgContext { @{TenantId=$tenant.ToString()} }
function Invoke-MgGraphRequest($Method,$Uri,$Body,$ContentType) {
    if ($Method -eq 'GET') {
        if ($Uri -match '/policies\?') {
            $name = ([Uri]::UnescapeDataString($Uri) -split "'")[1]
            return @{value=@($lookup.Values | Where-Object { $_.displayName -eq $name })}
        }
        if ($Uri -match '/signIns/([^?]+)') { return $events[$Matches[1]] }
        if ($Uri -match '/messages/') { return $delivery }
        if ($Uri -match '/users/') { return $pilotUser }
        throw "Unexpected read $Uri"
    }
    $doc = $Body | ConvertFrom-Json -AsHashtable
    if ($Method -eq 'POST') {
        $id = [Guid]::NewGuid().ToString()
        $doc.id = $id
        $lookup[$id] = $doc
    } elseif ($Method -eq 'PATCH') {
        $id = $Uri.Split('/')[-1]
        $lookup[$id].state = $doc.state
    } else { throw "Unexpected method $Method" }
    $writes.Add($Method)
    return @{id=$id}
}
function Expect-Rejection([scriptblock]$Action) {
    $rejected = $false
    try { & $Action | Out-Null } catch { $rejected = $true }
    if (-not $rejected) { throw 'Expected a rejected control.' }
}
$deploy = Join-Path $pilotDir 'Set-ExchangePilot.ps1'
& $deploy -PolicyFile "$Directory/report.json" -TenantId $tenant -WhatIf
if ($writes.Count) { throw 'WhatIf wrote a policy.' }
& $deploy -PolicyFile "$Directory/report.json" -TenantId $tenant | Out-Null
if ($lookup.Count -ne 4 -or ($writes -ne 'POST').Count) { throw 'Expected four report-only creates.' }
& $deploy -PolicyFile "$Directory/report.json" -TenantId $tenant | Out-Null
if ($writes.Count -ne 4) { throw 'A second deployment rewrote identical policies.' }
$existing = @($lookup.Values)[0]
$existing.conditions.users.includeUsers = @('All')
Expect-Rejection { & $deploy -PolicyFile "$Directory/enable.json" -TenantId $tenant }
if ($writes.Count -ne 4) { throw 'A policy outside the pilot scope was modified.' }
$existing.conditions.users.Remove('includeUsers')
& $deploy -PolicyFile "$Directory/enable.json" -TenantId $tenant | Out-Null
if (($lookup.Values | Where-Object state -ne 'enabled') -or $writes.Count -ne 8) { throw 'Expected in-place promotion.' }
$data = @(Get-Content "$Directory/report.json" -Raw | ConvertFrom-Json -AsHashtable)
$data[0].body.conditions.users.includeUsers = @('All')
$data | ConvertTo-Json -Depth 16 | Set-Content "$Directory/expanded.json"
Expect-Rejection { & $deploy -PolicyFile "$Directory/expanded.json" -TenantId $tenant }
if ($writes.Count -ne 8) { throw 'Invalid export caused a write.' }
$evidence = Join-Path $pilotDir 'Get-PilotEvidence.ps1'
foreach ($client in 'desktop','mobile','web') {
    $params = @{
        TenantId=$tenant; UserId=[Guid]::NewGuid(); WitnessUserId=[Guid]::NewGuid()
        ClientAppId=[Guid]::NewGuid(); PolicyId=[Guid]::NewGuid(); Client=$client
        RunId=[Guid]::NewGuid(); AllowedSignInId=[Guid]::NewGuid(); DeniedSignInId=[Guid]::NewGuid()
        Start=[DateTimeOffset]::UtcNow.AddMinutes(-10); MessageId='test-message'
    }
    $pilotUser = @{id=$params.UserId.ToString();mail='pilot@example.test'}
    $delivery = @{id='test-message';subject="Exchange pilot $client $($params.RunId)";sender=@{emailAddress=@{address=$pilotUser.mail}};receivedDateTime=[DateTimeOffset]::UtcNow.AddMinutes(-2).ToString('o');internetMessageId='<pilot@example.test>'}
    foreach ($pass in @($true,$false)) {
        $id = if ($pass) { $params.AllowedSignInId } else { $params.DeniedSignInId }
        $decision = if ($pass) { 'success' } else { 'failure' }
        $events[$id.ToString()] = @{
            id=$id.ToString();userId=$pilotUser.id;resourceTenantId=$tenant.ToString();appId=$params.ClientAppId.ToString()
            resourceId='00000002-0000-0ff1-ce00-000000000000';createdDateTime=[DateTimeOffset]::UtcNow.AddMinutes(-4).ToString('o')
            clientAppUsed=$(if($client -eq 'web'){'Browser'}else{'Mobile Apps and Desktop clients'})
            deviceDetail=@{operatingSystem=$(if($client -eq 'mobile'){'iOS'}else{'Windows 11'});isCompliant=$true}
            status=@{errorCode=$(if($pass){0}else{53003})};conditionalAccessStatus=$decision
            appliedConditionalAccessPolicies=@(@{id=$params.PolicyId.ToString();result=$decision})
            authenticationRequirement='multiFactorAuthentication'
            authenticationDetails=@(@{succeeded=$true;authenticationStepRequirement='Multifactor authentication'})
        }
    }
    $record = & $evidence @params
    if ($record.Client -ne $client) { throw 'Incorrect client receipt.' }
    $event = $events[$params.AllowedSignInId.ToString()]
    if ($client -eq 'mobile') {
        $event.deviceDetail.isCompliant=$false
        Expect-Rejection { & $evidence @params }
        $event.deviceDetail.isCompliant=$true
    }
    $event.appliedConditionalAccessPolicies[0].result = 'reportOnlySuccess'
    Expect-Rejection { & $evidence @params }
    $event.appliedConditionalAccessPolicies[0].result = 'success'
    $delivery.sender.emailAddress.address = 'different@example.test'
    Expect-Rejection { & $evidence @params }
}
Write-Output 'Policy deployment and Exchange evidence fixtures passed.'
