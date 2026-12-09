#requires -Version 7.2
param([Parameter(Mandatory)][string]$VisualizerPath)
$ErrorActionPreference = 'Stop'
$VisualizerPath = (Resolve-Path -LiteralPath $VisualizerPath).Path
$testDir = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$null = New-Item -ItemType Directory -Path $testDir
try {
    $generator = Join-Path $PSScriptRoot '../New-HierarchyReport.ps1'
    $fixture = Join-Path $PSScriptRoot 'hierarchy.json'
    $scopeId = 'mg-contoso-workloads'
    $options = @{ VisualizerPath = $VisualizerPath; ManagementGroupId = $scopeId; OutputPath = $testDir; InputFile = $fixture }
    & $generator @options
    $md = Get-Content -Raw -LiteralPath (Join-Path $testDir 'hierarchy.md')
    $html = Get-Content -Raw -LiteralPath (Join-Path $testDir 'hierarchy.html')
    foreach ($expected in 'Total Management Groups: 3', 'Total Subscriptions: 1', 'Production', 'Empty group', '00000000-0000-0000-0000-000000000001', 'mermaid') {
        if (-not $md.Contains($expected)) { throw "Expected in upstream Markdown: $expected" }
    }
    if ($html -notmatch 'Billing &lt;test&gt;' -or $md.Contains('Billing <test>') -or
        ($html + $md).Contains('parent-outside-report')) { throw 'Report escaping or scope check failed.' }

    # Exercise the scheduled entry point without a tenant. Reject additional calls, queries or verbs.
    function az {
        $expected = 'https://management.azure.com/providers/Microsoft.Management/managementGroups/mg-contoso-workloads?api-version=2020-05-01&$expand=children&$recurse=true'
        if (($args -join ' ') -cne "rest --method get --url $expected --output json --only-show-errors") {
            throw 'Unexpected Azure CLI invocation.'
        }
        $armCalls.Add($expected)
        $global:LASTEXITCODE = 0
        Get-Content -Raw -LiteralPath $fixture
    }
    $armCalls = [System.Collections.Generic.List[string]]::new()
    & $generator -ManagementGroupId $scopeId -VisualizerPath $VisualizerPath -OutputPath $testDir
    if ($armCalls.Count -ne 1 -or (Get-Content -Raw -LiteralPath (Join-Path $testDir 'hierarchy.md')) -cne $md) {
        throw 'The scheduled path must read the selected tree once and produce the same report.'
    }

    $tree = Get-Content -Raw -LiteralPath $fixture | ConvertFrom-Json -AsHashtable
    $options.InputFile = Join-Path $testDir 'modified.json'
    $tree.properties.children = @()
    $tree | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $options.InputFile
    & $generator @options
    $empty = Get-Content -Raw -LiteralPath (Join-Path $testDir 'hierarchy.md')
    if (-not $empty.Contains('Total Management Groups: 1') -or -not $empty.Contains('Total Subscriptions: 0')) {
        throw 'An empty management group must produce a one-group report.'
    }

    foreach ($case in 'wrong-root', 'duplicate-node', 'bad-resource-id') {
        $tree = Get-Content -Raw -LiteralPath $fixture | ConvertFrom-Json -AsHashtable
        switch ($case) {
            'wrong-root' { $tree.name = 'other' }
            'duplicate-node' { $tree.properties.children += $tree.properties.children[0] }
            'bad-resource-id' { $tree.properties.children[0].id = '/subscriptions/unknown' }
        }
        $tree | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $options.InputFile
        $failed = $false
        try { & $generator @options } catch { $failed = $true }
        if (-not $failed) { throw "Expected a validation error for $case" }
    }
    Write-Output 'Passed nested and empty hierarchy rendering, escaping, scope, duplicate and malformed ID checks.'
} finally {
    Get-ChildItem -File -LiteralPath $testDir | Remove-Item
    Remove-Item -LiteralPath $testDir
}
