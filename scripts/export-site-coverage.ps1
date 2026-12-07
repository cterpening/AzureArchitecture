[CmdletBinding()]
param([Parameter(Mandatory)][string] $OutputPath)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'read-catalog-entries.ps1')

$root = Split-Path $PSScriptRoot -Parent
$catalog = @{}
Get-ArchitectureCatalogEntry -CatalogPath (Join-Path $root 'catalog/azure-architecture-catalog.yaml') |
    ForEach-Object { $catalog.Add($_.Id, $_) }
$spec = Get-Content -LiteralPath (Join-Path $root 'catalog/site-mappings.json') -Raw -Encoding utf8 | ConvertFrom-Json
if ($spec.schema -ne 1 -or $spec.mappings -isnot [array] -or $spec.mappings.Count -eq 0) { throw 'Unsupported coverage mapping schema.' }
$keys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$urls = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$records = foreach ($m in $spec.mappings | Sort-Object id) {
    if ($m.id -cnotmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$' -or -not $keys.Add($m.id)) {
        throw 'Public coverage ID must be a unique lowercase slug.'
    }
    if ($m.catalog_ids -isnot [array] -or $m.catalog_ids.Count -eq 0) { throw 'Mapping needs a catalog ID.' }
    $source = $null
    $formats = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $related = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($id in $m.catalog_ids) {
        if (-not $catalog.ContainsKey($id) -or -not $related.Add($id)) { throw 'Unknown or duplicate catalog ID.' }
        $entry = $catalog[$id]
        if ($entry.Source -cnotmatch '^https://learn\.microsoft\.com/en-us/azure/architecture/(?:[a-z0-9-]+/)*[a-z0-9-]+$') {
            throw 'A mapped starter requires a canonical Microsoft Learn architecture URL.'
        }
        if ($null -ne $source -and $source -cne $entry.Source) { throw 'Variants must share one article URL.' }
        $source = $entry.Source
        if ($entry.Slug -cnotmatch '^[a-z0-9_-]+(?:/[a-z0-9_-]+)+$') { throw 'Unsafe catalog folder.' }
        $folder = Join-Path $root $entry.Slug
        $hasTf = Test-Path -LiteralPath (Join-Path $folder 'main.tf') -PathType Leaf
        $hasBicep = Test-Path -LiteralPath (Join-Path $folder 'bicep/main.bicep') -PathType Leaf
        if (-not ($hasTf -or $hasBicep)) { throw 'A mapped variant has no recognized entry file.' }
        if ($hasTf) { [void]$formats.Add('Terraform') }
        if ($hasBicep) { [void]$formats.Add('Bicep') }
    }
    if (-not $urls.Add($source)) { throw 'A Microsoft article cannot have two public IDs.' }
    # This literal is the entire public contract. Never serialize catalog rows,
    # paths, internal notes, or diagnostic output into a public asset.
    [ordered]@{id = $m.id; source = $source; formats = @($formats | Sort-Object); status = 'mapped'}
}
$json = ConvertTo-Json -InputObject @($records) -Depth 4 -EscapeHandling EscapeHtml -Compress
$text = [string]::Concat('window.STARTER_COVERAGE = ', $json, ';', [Environment]::NewLine)
[IO.File]::WriteAllText([IO.Path]::GetFullPath($OutputPath), $text, [Text.UTF8Encoding]::new($false))
