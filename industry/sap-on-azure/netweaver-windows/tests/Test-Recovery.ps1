[CmdletBinding()]
param([Parameter(Mandatory)][string]$SmbImage)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'Witness.ps1')
$site = Get-Content (Join-Path $root 'site.example.json') -Raw | ConvertFrom-Json
$id = [guid]::NewGuid().ToString('N')
$container = "sapnw-$id"
$tmp = Join-Path ([IO.Path]::GetTempPath()) $container
$null = New-Item $tmp -ItemType Directory
function Read-Share {
    param([string]$Output)
    docker exec $container smbclient '//127.0.0.1/profiles' -N -U pilot -m SMB3 -c 'get DEFAULT.PFL /tmp/independent.pfl' | Out-Null
    docker cp ("${container}:/tmp/independent.pfl") $Output
    Get-SapProfileDigest ([IO.File]::ReadAllBytes($Output)) $site.sid
}
function Assert-Rejected([scriptblock]$Action,[string]$Reason) {
    try { & $Action | Out-Null } catch { if ($_.Exception.Message -like "*$Reason*") { return }; throw }
    throw "Expected rejection for $Reason"
}
function Wait-Share {
    for ($i=0; $i -lt 30; $i++) {
        try { docker exec $container smbclient '//127.0.0.1/profiles' -N -U pilot -m SMB3 -c ls 2>$null | Out-Null; return } catch { Start-Sleep -Milliseconds 500 }
    }
    throw 'SMB server failed to become ready.'
}
try {
    docker run -d --network none --name $container $SmbImage | Out-Null
    Wait-Share
    $file = Join-Path $tmp 'source.pfl'
    [IO.File]::WriteAllText($file, "SAPSYSTEMNAME = PRD`n# $id`n")
    docker cp $file ("${container}:/tmp/source.pfl")
    docker exec $container smbclient '//127.0.0.1/profiles' -N -U pilot -m SMB3 -c 'put /tmp/source.pfl DEFAULT.PFL' | Out-Null
    $old = Read-Share (Join-Path $tmp 'before.pfl')

    $table = @('GetSystemInstanceList', 'OK', 'hostname, instanceNr, httpPort, httpsPort, startPriority, features, dispstatus',
        'prd-ascs, 0, 50013, 50014, 1, MESSAGESERVER|ENQUE, GREEN', 'prd-ers, 1, 50113, 50114, 0.5, ENQREP, GREEN',
        'nw-app1, 2, 50213, 50214, 3, ABAP|GATEWAY, GREEN', 'nw-app2, 2, 50213, 50214, 3, ABAP|GATEWAY, GREEN')
    $instances = @(Get-SapInstances $table $site.instances)
    Assert-Rejected { Get-SapInstances ($table -replace 'ENQREP, GREEN', 'ENQREP, YELLOW') $site.instances } 'Expected one healthy'
    Assert-Rejected { Get-SapInstances ($table + $table[-1]) $site.instances } 'Expected one healthy'
    $aliases = @($site.instances[0..2]) + @([pscustomobject]@{hostname='nw-app1.contoso.example';number='02';feature='ABAP'})
    Assert-Rejected { Get-SapInstances $table[0..5] $aliases } 'distinct SAP application hosts'
    Assert-Rejected { Assert-DistinctSapHosts @('NW-CENTRAL1','nw-central1.example') 'WSFC' } 'distinct WSFC hosts'
    Assert-Rejected { Assert-DistinctSapHosts @('nw-sql1.example','NW-SQL1') 'SQL AG' } 'distinct SQL AG hosts'
    $differentDomain = @($site.instances[0..2]) + @([pscustomobject]@{hostname='nw-app2.other.example';number='02';feature='ABAP'})
    Assert-Rejected { Get-SapInstances ($table -replace 'nw-app2,', 'nw-app2.contoso.example,') $differentDomain } 'Expected one healthy'
    Assert-Rejected { Get-SapProfileDigest ([IO.File]::ReadAllBytes($file)) 'TST' } 'ambiguous SID'
    $before = [ordered]@{ captured=[datetime]::UtcNow.ToString('o'); sid=$site.sid; cluster=$site.cluster
        ascs=@{group=$site.ascsGroup;owner='nw-central1'}; ers=@{group=$site.ersGroup;owner='nw-central2'}
        profile=$site.profileFile; sha256=$old; instances=$instances
        sql=@{database='PRD';listener=$site.sqlListener;primary='nw-sql1';secondary='nw-sql2'
            group_id=[guid]::NewGuid().ToString(); database_id=[guid]::NewGuid().ToString()} }
    $a = Join-Path $tmp 'before.json'
    $b = Join-Path $tmp 'after.json'
    $before | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $a
    docker stop $container | Out-Null
    docker start $container | Out-Null
    Wait-Share
    $after = Get-Content -LiteralPath $a -Raw | ConvertFrom-Json
    $after.sha256 = Read-Share (Join-Path $tmp 'after.pfl')
    $after.ascs.owner='nw-central2'; $after.ers.owner='nw-central1'
    $after.sql.primary='nw-sql2'; $after.sql.secondary='nw-sql1'
    $after.captured=[datetime]::UtcNow.ToString('o')
    $after | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $b
    $comparison = Join-Path $root 'Compare-NetWeaverWitness.ps1'
    & $comparison -Before $a -After $b | Out-Null
    $after.instances[3].host = $after.instances[2].host + '.contoso.example'
    $after | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $b
    Assert-Rejected { & $comparison -Before $a -After $b } 'distinct SAP application hosts'
    $after.instances[3].host = $instances[3].host
    $after.ers.owner = $after.ascs.owner
    $after | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $b
    Assert-Rejected { & $comparison -Before $a -After $b } 'separate nodes'
    $after.ers.owner = 'nw-central1'
    $after.sql.primary='nw-sql1'
    $after | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $b
    Assert-Rejected { & $comparison -Before $a -After $b } 'did not reverse'
    $after.sql.primary='nw-sql2'; $after.ascs.owner='nw-central1'
    $after | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $b
    Assert-Rejected { & $comparison -Before $a -After $b } 'did not change'
    $after.ascs.owner='nw-central2'
    [IO.File]::AppendAllText($file, "# unexpected profile drift`n")
    docker cp $file ("${container}:/tmp/source.pfl")
    docker exec $container smbclient '//127.0.0.1/profiles' -N -U pilot -m SMB3 -c 'put /tmp/source.pfl NEW.PFL; rename DEFAULT.PFL OLD.PFL; rename NEW.PFL DEFAULT.PFL'
    $after.sha256=Read-Share (Join-Path $tmp 'changed.pfl')
    $after | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $b
    Assert-Rejected { & $comparison -Before $a -After $b } 'shared profile changed'
    Write-Output 'Verified a fresh SMB3 profile read after server restart, SAPControl table checks and both role-transition comparisons.'
} finally {
    docker rm -f $container | Out-Null
    foreach ($file in 'source.pfl','before.pfl','after.pfl','changed.pfl','before.json','after.json') {
        $item = Join-Path $tmp $file
        if (Test-Path -LiteralPath $item) { Remove-Item -LiteralPath $item }
    }
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp }
}
