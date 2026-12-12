# Apply the policies rendered by main.bicep to the authorized tenant.
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$PolicyFile,
    [Parameter(Mandatory)][Guid]$TenantId
)
$ErrorActionPreference = 'Stop'
$context = Get-MgContext
if (-not $context -or $context.TenantId -ne $TenantId.ToString()) {
    throw 'Connect Microsoft Graph PowerShell to the designated pilot tenant.'
}
$policies = @(Get-Content -LiteralPath $PolicyFile -Raw | ConvertFrom-Json -AsHashtable)
$profiles = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'terraform/profiles.json') -Raw | ConvertFrom-Json -AsHashtable

function Assert-Set($Actual, $Expected, $Label) {
    if ((@($Actual | Sort-Object) -join '|') -cne (@($Expected | Sort-Object) -join '|')) { throw "Unexpected $Label." }
}

function Assert-NoExtraSettings($Object, $Known, $Label) {
    if (-not $Object) { return }
    foreach ($key in $Object.Keys) {
        if ($key -in $Known -or $key -eq '@odata.type') { continue }
        $value = $Object[$key]
        if ($null -ne $value -and @($value).Count -gt 0) { throw "Existing $Label contains an additional setting ($key)." }
    }
}

# Validate scope and controls before the first write, even for a locally edited export.
Assert-Set ($policies | ForEach-Object { $_.key }) $profiles.Keys 'profile keys'
$groups = $policies[0].body.conditions.users
$pilot = [Guid]::Parse(@($groups.includeGroups)[0])
$emergency = [Guid]::Parse(@($groups.excludeGroups)[0])
if ($pilot -eq $emergency -or $pilot -eq [Guid]::Empty -or $emergency -eq [Guid]::Empty) {
    throw 'Supply distinct pilot and emergency security group IDs.'
}
$state = $policies[0].body.state
if ($state -notin 'enabled','enabledForReportingButNotEnforced') { throw 'Unknown rollout state.' }
$base = 'https://graph.microsoft.com/v1.0/identity/conditionalAccess/policies'
$actions = foreach ($item in $policies) {
    $body = $item.body
    $profile = $profiles[$item.key]
    $name = "Exchange pilot - $($profile.name)"
    if ($body.displayName -cne $name -or $body.state -ne $state) { throw 'Unexpected policy name or rollout state.' }
    $conditions = $body.conditions
    Assert-Set $body.Keys @('displayName','state','conditions','grantControls') 'policy fields'
    Assert-Set $conditions.users.Keys @('includeGroups','excludeGroups') 'user scope fields'
    Assert-Set $conditions.users.includeGroups @($pilot.ToString()) 'included groups'
    Assert-Set $conditions.users.excludeGroups @($emergency.ToString()) 'excluded groups'
    Assert-Set $conditions.applications.Keys @('includeApplications') 'application fields'
    Assert-Set $conditions.applications.includeApplications @('00000002-0000-0ff1-ce00-000000000000') 'Exchange Online application'
    Assert-Set $conditions.clientAppTypes $profile.clients 'client types'
    $keys = @('applications','users','clientAppTypes')
    if ($profile.platforms.Count) {
        $keys += 'platforms'
        Assert-Set $conditions.platforms.Keys @('includePlatforms') 'platform fields'
        Assert-Set $conditions.platforms.includePlatforms $profile.platforms 'platforms'
    }
    Assert-Set $conditions.Keys $keys 'conditions'
    Assert-Set $body.grantControls.Keys @('operator','builtInControls') 'grant fields'
    Assert-Set $body.grantControls.builtInControls $profile.controls 'grant controls'
    if ($body.grantControls.operator -cne 'AND') { throw 'All requested controls must be required.' }

    $filter = [Uri]::EscapeDataString("displayName eq '$name'")
    $found = Invoke-MgGraphRequest -Method GET -Uri "$base`?`$filter=$filter"
    if ($found.'@odata.nextLink' -or @($found.value).Count -gt 1) { throw "Ambiguous existing policy $name." }
    if (@($found.value).Count -eq 1) {
        $prior = $found.value[0]
        Assert-Set $prior.conditions.users.includeGroups @($pilot.ToString()) 'existing pilot group'
        Assert-Set $prior.conditions.users.excludeGroups @($emergency.ToString()) 'existing emergency group'
        Assert-Set $prior.conditions.applications.includeApplications $conditions.applications.includeApplications 'existing target app'
        Assert-NoExtraSettings $prior.conditions.users @('includeGroups','excludeGroups') 'user scope'
        Assert-NoExtraSettings $prior.conditions.applications @('includeApplications') 'application scope'
        Assert-NoExtraSettings $prior.conditions @('users','applications','platforms','clientAppTypes') 'conditions'
        Assert-NoExtraSettings $prior.conditions.platforms @('includePlatforms') 'platforms'
        Assert-Set $prior.conditions.platforms.includePlatforms $profile.platforms 'existing platforms'
        Assert-Set $prior.conditions.clientAppTypes $profile.clients 'existing client types'
        Assert-NoExtraSettings $prior.grantControls @('operator','builtInControls') 'grants'
        Assert-Set $prior.grantControls.builtInControls $profile.controls 'existing controls'
        if ($prior.grantControls.operator -cne 'AND' -or $prior.sessionControls) { throw 'Existing policy has additional controls.' }
        $method = if ($prior.state -eq $state) { 'GET' } else { 'PATCH' }
        [pscustomobject]@{ Key=$item.key; Name=$name; ID=[Guid]::Parse($prior.id); Method=$method; Body=@{state=$state} }
    } else {
        [pscustomobject]@{ Key=$item.key; Name=$name; ID=$null; Method='POST'; Body=$body }
    }
}
foreach ($action in $actions) {
    $id = $action.ID
    if ($action.Method -eq 'GET') {
        [pscustomobject]@{ Profile=$action.Key; PolicyId=$id; State=$state }
        continue
    }
    if ($PSCmdlet.ShouldProcess("$TenantId / $($action.Name)", "$($action.Method) $state")) {
        $uri = if ($id) { "$base/$id" } else { $base }
        $result = Invoke-MgGraphRequest -Method $action.Method -Uri $uri -ContentType 'application/json' -Body ($action.Body | ConvertTo-Json -Depth 12 -Compress)
        if (-not $id) { $id = [Guid]::Parse($result.id) }
        [pscustomobject]@{ Profile=$action.Key; PolicyId=$id; State=$state }
    }
}
