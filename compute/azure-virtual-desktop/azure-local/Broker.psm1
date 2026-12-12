$ErrorActionPreference = 'Stop'
$script:avdVersion = '2024-04-03'

function Invoke-BrokerArm {
    param([string]$Method, [string]$Path, [string]$Version, [object]$Payload, [switch]$Missing)
    $request = @{Method=$Method; Path=($Path + '?api-version=' + $Version); ErrorAction='Stop'}
    if ($null -ne $Payload) { $request.Payload = $Payload | ConvertTo-Json -Depth 8 -Compress }
    $result = Invoke-AzRestMethod @request
    if ($Missing -and $result.StatusCode -eq 404) { return }
    if ($result.StatusCode -lt 200 -or $result.StatusCode -ge 300) { throw "ARM $Method $Path returned HTTP $($result.StatusCode)." }
    if ($result.Content) { $result.Content | ConvertFrom-Json }
}

function Get-PoolHosts {
    param([string]$PoolId)
    $page = Invoke-BrokerArm GET ($PoolId + '/sessionHosts') $script:avdVersion
    while ($page) {
        $page.value
        if (-not $page.nextLink) { break }
        $uri = [uri]$page.nextLink
        if ($uri.Scheme -ne 'https' -or $uri.Host -ne 'management.azure.com' -or $uri.AbsolutePath -ne ($PoolId + '/sessionHosts')) {
            throw 'Unexpected ARM session-host pagination link.'
        }
        $next = Invoke-AzRestMethod -Method GET -Uri $uri.AbsoluteUri -ErrorAction Stop
        if ($next.StatusCode -ne 200) { throw 'Unable to read the next page of hosts.' }
        $page = $next.Content | ConvertFrom-Json
    }
}

function Get-LocalEnrollment {
    [CmdletBinding()]
    param([pscustomobject]$Config, [pscustomobject]$Inventory, [string]$Fqdn)
    $target = @($Inventory.hosts | Where-Object fqdn -EQ $Fqdn)
    if ($target.Count -ne 1 -or $Fqdn -notmatch '^[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$') { throw 'Supply one inventoried, domain-qualified session host.' }
    $arcId = $target[0].arcMachineId
    if ($arcId -notmatch '^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\.HybridCompute/machines/[^/]+$') {
        throw 'The host must be an Arc-enabled Azure Local VM.'
    }
    $machine = Invoke-BrokerArm GET $arcId '2024-07-10'
    $instanceId = $arcId + '/providers/Microsoft.AzureStackHCI/virtualMachineInstances/default'
    $vm = Invoke-BrokerArm GET $instanceId '2024-01-01'
    if ($machine.properties.status -ne 'Connected' -or $vm.properties.provisioningState -ne 'Succeeded' -or
        $vm.extendedLocation.name -ne $Inventory.customLocationId -or $vm.extendedLocation.type -ne 'CustomLocation' -or
        $vm.properties.osProfile.computerName -ne $Fqdn.Split('.')[0]) {
        throw 'Arc connectivity, Azure Local VM identity, computer name or custom location did not match.'
    }
    $pool = Invoke-BrokerArm GET $Config.poolId $script:avdVersion
    if ($pool.properties.hostPoolType -ne 'Pooled' -or $pool.properties.preferredAppGroupType -ne 'RailApplications') { throw 'Unexpected AVD host pool configuration.' }
    if ($Config.appId -notmatch '/applicationGroups/[^/]+/applications/[^/]+$') { throw 'Unexpected application resource ID.' }
    $groupId = $Config.appId -replace '/applications/[^/]+$',''
    $group = Invoke-BrokerArm GET $groupId $script:avdVersion
    $workspace = Invoke-BrokerArm GET $Config.workspaceId $script:avdVersion
    if ($group.properties.hostPoolArmPath -ne $Config.poolId -or $group.properties.applicationGroupType -ne 'RemoteApp' -or
        $groupId -notin @($workspace.properties.applicationGroupReferences)) { throw 'The application group and workspace do not publish the intended pool.' }
    $app = Invoke-BrokerArm GET $Config.appId $script:avdVersion
    if ($app.properties.filePath -ne 'C:\Program Files\AvdPilot\ProfilePad.exe' -or -not $app.properties.showInPortal) { throw 'The pilot RemoteApp is unavailable.' }
    $registered = $null
    foreach ($hostEntry in @(Get-PoolHosts $Config.poolId)) {
        $name = ($hostEntry.name -split '/')[-1]
        $declared = @($Inventory.hosts | Where-Object fqdn -EQ $name)
        if ($declared.Count -ne 1) { throw "Unexpected session host $name in the Azure Local-only pool." }
        $reported = $hostEntry.properties.resourceId
        $expected = $declared[0].arcMachineId
        if ($reported -and $reported -notin @($expected, ($expected + '/providers/Microsoft.AzureStackHCI/virtualMachineInstances/default'))) {
            throw "Broker VM identity differs from the Azure Local inventory for $name."
        }
        if ($name -eq $Fqdn) { $registered = $hostEntry }
    }
    [pscustomobject]@{Fqdn=$Fqdn; ArcMachineId=$arcId; CustomLocationId=$vm.extendedLocation.name; PoolId=$Config.poolId; BrokerStatus=$registered.properties.status}
}

function Get-ShortRegistrationToken {
    param([string]$PoolId)
    $path = $PoolId + '/retrieveRegistrationToken'
    $current = Invoke-BrokerArm POST $path $script:avdVersion -Missing
    $now = [DateTimeOffset]::UtcNow
    if (-not $current.token -or [DateTimeOffset]$current.expirationTime -lt $now.AddMinutes(10)) {
        $payload = @{properties=@{registrationInfo=@{registrationTokenOperation='Update';expirationTime=$now.AddHours(2).ToString('o')}}}
        $null = Invoke-BrokerArm PATCH $PoolId $script:avdVersion $payload
        $current = Invoke-BrokerArm POST $path $script:avdVersion
    }
    if (-not $current.token) { throw 'Azure did not return a registration token.' }
    ConvertTo-SecureString $current.token -AsPlainText -Force
}
Export-ModuleMember -Function Get-LocalEnrollment, Get-ShortRegistrationToken
