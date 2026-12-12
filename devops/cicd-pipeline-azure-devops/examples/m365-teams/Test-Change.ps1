[CmdletBinding()]
param([Parameter(Mandatory)][string] $ArtifactDirectory)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot Promotion.ps1)
. (Join-Path $PSScriptRoot PolicyConfiguration.ps1)
$source = Join-Path $PSScriptRoot change.json
$change = Read-PilotChange $source
# Rehearse both tenant transitions with independent service states and verify the pinned DSC actually compiles.
$fixture = @{ staging = $change.before; production = $change.before; writes = 0 }
function Invoke-FixtureChange([string]$environment,[string]$direction) {
    $readFixture = {
        [pscustomobject]@{ Identity = 'Tag:PilotChat'; Ensure = 'Present';
            AllowGiphy = $fixture[$environment].AllowGiphy; AllowStickers = $fixture[$environment].AllowStickers }
    }
    $writeFixture = { param($target) $fixture[$environment] = $target; $fixture.writes++ }
    Invoke-PilotChange -Change $change -Direction $direction -Read $readFixture -Apply $writeFixture
}
foreach ($environment in 'staging','production') {
    if ((Invoke-FixtureChange $environment Forward) -cne 'Applied' -or
        (Invoke-FixtureChange $environment Forward) -cne 'AlreadyConverged') { throw 'Forward/replay failed.' }
}
foreach ($environment in 'staging','production') {
    if ((Invoke-FixtureChange $environment Rollback) -cne 'Applied' -or
        (Invoke-FixtureChange $environment Rollback) -cne 'AlreadyConverged') { throw 'Rollback/replay failed.' }
}
$fixture.staging = [pscustomobject]@{ AllowGiphy = $false; AllowStickers = $false }
try {
    $null = Invoke-FixtureChange staging Forward
    throw 'Unexpected drift was accepted.'
} catch {
    if ($_.Exception.Message -ne 'Unexpected tenant drift before deployment.') { throw }
}
if ($fixture.writes -ne 4) { throw 'Unexpected fixture writes.' }

$tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
try {
    foreach ($state in 'before','after') {
        $path = Join-Path $tmp $state
        $config = $change.$state
        PilotPolicy -PolicyName $change.identity -AllowGiphy $config.AllowGiphy -AllowStickers $config.AllowStickers -ApplicationId ([guid]::Empty) -TenantId '00000000-0000-0000-0000-000000000001' -CertificateThumbprint ('1'*40) -OutputPath $path | Out-Null
        $compiled = Get-Content (Join-Path $path 'localhost.mof') -Raw
        if ($compiled -notmatch 'TeamsMessagingPolicy' -or $compiled -notmatch '2[.]26[.]1202[.]1' -or
            $compiled -notmatch 'Identity\s*=\s*"PilotChat"' -or
            $compiled -notmatch ('AllowGiphy\s*=\s*' + $config.AllowGiphy.ToString()) -or
            $compiled -notmatch ('AllowStickers\s*=\s*' + $config.AllowStickers.ToString())) {
            throw 'Compiled tenant configuration differs from the change.'
        }
    }
} finally {
    foreach ($state in 'before','after') {
        $path = Join-Path $tmp $state
        $file = Join-Path $path 'localhost.mof'
        if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
        if ((Test-Path -LiteralPath $path) -and -not (Get-ChildItem -LiteralPath $path -Force)) { Remove-Item -LiteralPath $path }
    }
    if ((Test-Path -LiteralPath $tmp) -and -not (Get-ChildItem -LiteralPath $tmp -Force)) { Remove-Item -LiteralPath $tmp }
}
$null = New-Item -ItemType Directory -Force -Path $ArtifactDirectory
Copy-Item -LiteralPath $source -Destination (Join-Path $ArtifactDirectory 'change.json')
(Get-FileHash -Algorithm SHA256 -LiteralPath $source).Hash | Set-Content -Encoding ascii -LiteralPath (Join-Path $ArtifactDirectory 'sha256.txt')
Write-Output 'Validated two Microsoft365DSC MOFs, forward staging/production promotion, replay, rollback and drift rejection.'
