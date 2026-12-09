#requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ManagementGroupId,
    [Parameter(Mandatory)][string]$VisualizerPath,
    [Parameter(Mandatory)][string]$OutputPath,
    [string]$InputFile
)

$ErrorActionPreference = 'Stop'
$release = '7782ca4727b7b486d76ba42343e1e8596d287920' # Azure Governance Visualizer 6.7.4
$functions = @('addRowToTable', 'processHierarchyMapOnly', 'prepareData', 'processDiagramMermaid', 'buildMD')
$functionPaths = @($functions | ForEach-Object { "pwsh/dev/functions/$_.ps1" })
$head = git -C $VisualizerPath rev-parse HEAD
if ($LASTEXITCODE -ne 0 -or $head -ne $release) { throw "Expected Visualizer 6.7.4 at $release" }
git -C $VisualizerPath diff --quiet HEAD -- @functionPaths
if ($LASTEXITCODE -ne 0) { throw 'The checked-out Visualizer renderer has local changes.' }
foreach ($path in $functionPaths) { . (Join-Path $VisualizerPath $path) }

if ($InputFile) {
    $json = Get-Content -LiteralPath $InputFile -Raw
} else {
    $group = [Uri]::EscapeDataString($ManagementGroupId)
    $uri = 'https://management.azure.com/providers/Microsoft.Management/managementGroups/{0}?api-version=2020-05-01&$expand=children&$recurse=true' -f $group
    $json = az rest --method get --url $uri --output json --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Unable to read the selected management group hierarchy.' }
}
$groupResource = ($json -join [Environment]::NewLine) | ConvertFrom-Json -AsHashtable
$groupType = 'Microsoft.Management/managementGroups'
if ($groupResource.type -ne $groupType -or $groupResource.name -ne $ManagementGroupId -or
    $groupResource.id -ne "/providers/$groupType/$ManagementGroupId" -or -not $groupResource.properties) {
    throw 'The ARM response does not match the requested management group.'
}

# The upstream Mermaid writer inserts node IDs into its grammar and display names into Markdown.
# Encode node IDs reversibly and escape punctuation in labels before passing tenant data to it.
function Get-NodeId([string]$value) {
    'mg_' + [regex]::Replace($value, '[^a-zA-Z0-9-]', { param($m) '_{0:x4}_' -f [int][char]$m.Value })
}
function Get-Label([string]$value) {
    [regex]::Replace($value, '[^\p{L}\p{N} .-]', { param($m) '&#{0};' -f [int][char]$m.Value })
}

$htEntities = @{}
$inventory = [System.Collections.Generic.List[object]]::new()
function Add-Entity($node, [string[]]$ancestorIds, [string]$parentName) {
    $isGroup = $node.type -eq $groupType
    $id = [string]$node.name
    $name = [string]$node.displayName
    if (-not $id -or -not $name) { throw 'An ARM hierarchy node is missing its name or display name.' }
    if ($isGroup -and $node.id -eq "/providers/$groupType/$id") {
        $key = Get-NodeId $id
    } elseif ($node.type -eq '/subscriptions' -and $node.id -eq "/subscriptions/$id" -and
        $id -match '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' -and -not $node.children) {
        $key = $id
    } else {
        throw 'Unexpected ARM resource type or hierarchy node ID.'
    }
    if ($htEntities.ContainsKey($key)) { throw 'Duplicate node in the ARM hierarchy.' }
    $parent = if ($ancestorIds.Count) { $ancestorIds[-1] } else { 'reportScope' }
    $htEntities[$key] = [pscustomobject]@{
        Id = $key
        Type = $node.type
        Parent = $parent
        ParentNameChain = $ancestorIds
        ParentDisplayName = $parentName
        DisplayName = Get-Label $name
    }
    $inventory.Add([pscustomobject]@{
        Level = $ancestorIds.Count
        Kind = if ($isGroup) { 'Management group' } else { 'Subscription' }
        Name = $name
        ResourceId = $node.id
        ParentId = if ($ancestorIds.Count) { $sourceIds[$parent] } else { '' }
    })
    $sourceIds[$key] = $node.id
    foreach ($child in $node.children) {
        Add-Entity $child (@($ancestorIds) + $key) (Get-Label $name)
    }
}

$sourceIds = @{}
Add-Entity (@{
    name = $groupResource.name
    type = $groupResource.type
    id = $groupResource.id
    displayName = $groupResource.properties.displayName
    children = $groupResource.properties.children
}) @() 'Report scope'

# Supply the inputs used by the release's hierarchy-only processing and GitHub Markdown rendering.
$ManagementGroupId = Get-NodeId $ManagementGroupId
$HierarchyMapOnly = $true
$getMgParentId = 'reportScope'
$mermaidprnts = 'reportScope'
$MermaidDirection = 'TD'
$azAPICallConf = @{
    htParameters = @{ onAzureDevOpsOrGitHubActions = $true; onGitHubActions = $true }
    checkContext = @{ Tenant = @{ Id = $groupResource.properties.tenantId } }
}
$newTable = [System.Collections.ArrayList]::new()
$htMgDetails = @{}
$htSubDetails = @{}
$DirectorySeparatorChar = [IO.Path]::DirectorySeparatorChar
$fileName = 'hierarchy'
processHierarchyMapOnly
prepareData
$null = [IO.Directory]::CreateDirectory($OutputPath)
buildMD
$inventory | ConvertTo-Html -Title 'Management group hierarchy' -Property Level,Kind,Name,ResourceId,ParentId |
    Set-Content -LiteralPath (Join-Path $OutputPath 'hierarchy.html') -Encoding utf8
