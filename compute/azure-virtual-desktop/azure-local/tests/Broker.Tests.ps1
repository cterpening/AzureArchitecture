$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '../Broker.psm1') -Force
$sub = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/hci/providers/'
$arc = $sub + 'Microsoft.HybridCompute/machines/node01'
$pool = $sub + 'Microsoft.DesktopVirtualization/hostPools/pilot'
$custom = $sub + 'Microsoft.ExtendedLocation/customLocations/rack'
$groupId = $sub + 'Microsoft.DesktopVirtualization/applicationGroups/pilot'
$config = [pscustomobject]@{poolId=$pool;appId=$groupId+'/applications/profile-pad';workspaceId=$sub+'Microsoft.DesktopVirtualization/workspaces/w'}
$inventory = [pscustomobject]@{customLocationId=$custom;hosts=@([pscustomobject]@{fqdn='node01.corp.test';arcMachineId=$arc})}
$global:pilot = @{status='Available';custom=$custom;machine=$arc;expires=[DateTimeOffset]::UtcNow.AddHours(-1);token='old';writes=0;other=$false}
function global:Invoke-AzRestMethod {
    param($Method,$Path,$Payload,$ErrorAction)
    $withoutQuery = $Path.Split('?')[0]
    $v = $Path.Split('=')[-1]
    if ($withoutQuery.EndsWith('/retrieveRegistrationToken')) {
        if ($Method -ne 'POST' -or $v -ne '2024-04-03') { throw 'Bad registration request' }
        $data = @{token=$global:pilot.token;expirationTime=$global:pilot.expires.ToString('o')}
    } elseif ($Method -eq 'PATCH') {
        $info = ($Payload | ConvertFrom-Json).properties.registrationInfo
        if ($info.registrationTokenOperation -ne 'Update') { throw 'Bad token rotation' }
        $global:pilot.writes++
        $global:pilot.expires=[DateTimeOffset]$info.expirationTime
        $global:pilot.token='new-fixture'
        $data = @{}
    } elseif ($withoutQuery.EndsWith('/userSessions')) {
        $data = @{value=@(@{name='pilot/node01.corp.test/7';properties=@{userPrincipalName='pilot@corp.test';sessionState='Active'}})}
    } elseif ($withoutQuery -eq $groupId) {
        $data = @{properties=@{hostPoolArmPath=$pool;applicationGroupType='RemoteApp'}}
    } elseif ($withoutQuery -eq $config.workspaceId) {
        $data = @{properties=@{applicationGroupReferences=@($groupId)}}
    } elseif ($withoutQuery.EndsWith('/sessionHosts')) {
        $hostData = @{name='pilot/node01.corp.test';properties=@{status=$global:pilot.status;resourceId=$global:pilot.machine}}
        $rows = @($hostData)
        if ($global:pilot.other) { $rows += @{name='pilot/unlisted.corp.test';properties=@{}} }
        $data = @{value=$rows}
    } elseif ($withoutQuery.EndsWith('/virtualMachineInstances/default')) {
        if ($v -ne '2024-01-01') { throw 'Unexpected HCI API version' }
        $data = @{properties=@{provisioningState='Succeeded';osProfile=@{computerName='node01'}};extendedLocation=@{name=$global:pilot.custom;type='CustomLocation'}}
    } elseif ($withoutQuery -eq $global:pilot.machine -or $withoutQuery.EndsWith('/machines/node01')) {
        $data = @{properties=@{status='Connected'}}
    } elseif ($withoutQuery.EndsWith('/hostPools/pilot')) {
        $data = @{properties=@{hostPoolType='Pooled';preferredAppGroupType='RailApplications'}}
    } else {
        $data = @{properties=@{filePath='C:\Program Files\AvdPilot\ProfilePad.exe';showInPortal=$true}}
    }
    [pscustomobject]@{StatusCode=200;Content=($data | ConvertTo-Json -Depth 10 -Compress)}
}
function Expect-Failure([scriptblock]$action, [string]$message) {
    try { & $action; throw 'No expected failure' }
    catch { if ($_.Exception.Message -notlike ('*' + $message + '*')) { throw } }
}
$checked = Get-LocalEnrollment $config $inventory 'node01.corp.test'
if ($checked.BrokerStatus -ne 'Available' -or $checked.ArcMachineId -ne $arc) { throw 'Missing broker/Arc association' }
$global:pilot.custom = $custom+'other'
Expect-Failure { Get-LocalEnrollment $config $inventory 'node01.corp.test' } 'custom location'
$global:pilot.custom = $custom
$global:pilot.other = $true
Expect-Failure { Get-LocalEnrollment $config $inventory 'node01.corp.test' } 'Unexpected session host'
$global:pilot.other = $false
$global:pilot.machine = $sub+'Microsoft.Compute/virtualMachines/node01'
Expect-Failure { Get-LocalEnrollment $config $inventory 'node01.corp.test' } 'Broker VM identity differs'
$global:pilot.machine = $arc
$first = Get-ShortRegistrationToken $pool
$second = Get-ShortRegistrationToken $pool
if ($first -isnot [securestring] -or $second -isnot [securestring] -or $global:pilot.writes -ne 1) { throw 'Token was exposed or needlessly rotated.' }
$share = '\\nas.corp.test\avd-profiles'
$profile = & (Join-Path $PSScriptRoot '../Set-LocalProfile.ps1') -Share $share -WhatIf
if ($profile.VHDLocations -ne $share -or $profile.VolumeType -ne 'VHDX') { throw 'Profile share mismatch' }
$root = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) ('local-avd-proof-' + [guid]::NewGuid()))).FullName
$paths = @($root, (Join-Path $root 'AppData'), (Join-Path $root 'AppData/Roaming'), (Join-Path $root 'AppData/Roaming/AvdPilot'))
$note = Join-Path $paths[-1] 'profile-note.txt'
$inputs = Join-Path $root 'deployment.json'
$inventoryPath = Join-Path $root 'inventory.json'
try {
    foreach ($path in $paths) { [IO.Directory]::CreateDirectory($path) | Out-Null }
    [IO.File]::WriteAllText($note, 'A note saved by the pilot')
    $hash = (Get-FileHash $note).Hash
    $config | ConvertTo-Json -Depth 8 | Set-Content $inputs
    $inventory | Add-Member -NotePropertyName profileShare -NotePropertyValue $share
    $inventory | ConvertTo-Json -Depth 8 | Set-Content $inventoryPath
    $global:proofRoot = $root
    $global:proofShare = $share
    function global:Invoke-Command { param($ComputerName,[switch]$UseSSL,$Authentication,$ScriptBlock,$ArgumentList) & $ScriptBlock @ArgumentList }
    function global:Get-CimInstance {
        param($ClassName,$Filter)
        if ($ClassName -eq 'Win32_Process') {
            return [pscustomobject]@{SessionId=7;ExecutablePath='C:\Program Files\AvdPilot\ProfilePad.exe'}
        }
        [pscustomobject]@{LocalPath=$global:proofRoot}
    }
    function global:Invoke-CimMethod { param($InputObject,$MethodName) [pscustomobject]@{Sid='S-1-5-21-1234'} }
    function global:Get-ItemProperty {
        param($LiteralPath)
        if ($LiteralPath -like '*Sessions*') { return [pscustomobject]@{Status=0;Error=0} }
        [pscustomobject]@{VHDLocations=@($global:proofShare)}
    }
    $check = Join-Path $PSScriptRoot '../Test-PilotSession.ps1'
    $proof = & $check $inputs $inventoryPath 'node01.corp.test' 'pilot@corp.test' $hash | ConvertFrom-Json
    if ($proof.Evidence.SHA256 -ne $hash -or $proof.Evidence.SessionId -ne 7) { throw 'Pilot session evidence mismatch' }
    Expect-Failure { & $check $inputs $inventoryPath 'node01.corp.test' 'pilot@corp.test' ('a'*64) } 'does not match'
} finally {
    foreach ($file in $note, $inputs, $inventoryPath) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file } }
    for ($i = $paths.Count - 1; $i -ge 0; $i--) { if (Test-Path -LiteralPath $paths[$i]) { [IO.Directory]::Delete($paths[$i]) } }
}
'Verified Arc/custom location, AVD feed, secure token reuse, and process/session/profile evidence including a mismatched file.'
