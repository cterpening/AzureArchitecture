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
$entryFiles = [ordered]@{
    terraform = 'terraform/main.tf'; bicep = 'bicep/main.bicep'
    avm_terraform = 'AVM_Terraform/main.tf'; avm_bicep = 'AVM_Bicep/main.bicep'
}
$records = foreach ($m in $spec.mappings | Sort-Object id) {
    if ($m.id -cnotmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$' -or -not $keys.Add($m.id)) {
        throw 'Public coverage ID must be a unique lowercase slug.'
    }
    if ($m.catalog_ids -isnot [array] -or $m.catalog_ids.Count -eq 0) { throw 'Mapping needs a catalog ID.' }
    $source = $null
    $formats = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $related = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $statuses = @{}
    $starters = [ordered]@{}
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
        if (-not $starters.Contains($entry.Slug)) {
            if (-not (Test-Path -LiteralPath (Join-Path $folder 'README.md') -PathType Leaf)) {
                throw 'A mapped starter requires a README.md.'
            }
            $starters[$entry.Slug] = [ordered]@{
                name = $entry.Name
                url = "https://github.com/cterpening/AzureArchitecture/blob/main/$($entry.Slug)/README.md"
            }
        }
        $found = $false
        foreach ($variant in $entryFiles.Keys) {
            $recorded = $entry.Verification.ContainsKey($variant)
            if (-not (Test-Path -LiteralPath (Join-Path $folder $entryFiles[$variant]) -PathType Leaf)) {
                if ($recorded) { throw "A verified variant has no recognized entry file." }
                continue
            }
            $found = $true
            [void]$formats.Add($(if ($variant.EndsWith('terraform')) { 'Terraform' } else { 'Bicep' }))
            $status = if ($recorded) { $entry.Verification[$variant] } else { 'unverified' }
            if ($status -cnotin @('offline_passed', 'unverified')) { throw 'Unknown public verification status.' }
            # An article with several starters may claim a shared variant as verified
            # only if every available instance has that verification.
            if ($statuses[$variant] -ne 'unverified') { $statuses[$variant] = $status }
        }
        if (-not $found) { throw 'A mapped variant has no recognized entry file.' }
    }
    if (-not $urls.Add($source)) { throw 'A Microsoft article cannot have two public IDs.' }
    # Export the reviewed fields explicitly so new catalog metadata stays out of the site asset.
    $variants = foreach ($variant in $entryFiles.Keys) {
        if ($statuses.ContainsKey($variant)) { [ordered]@{id = $variant; verification = $statuses[$variant]} }
    }
    [ordered]@{
        id = $m.id
        source = $source
        formats = @($formats | Sort-Object)
        status = 'mapped'
        variants = @($variants)
        starters = @($starters.Values)
    }
}
$json = ConvertTo-Json -InputObject @($records) -Depth 4 -EscapeHandling EscapeHtml -Compress
$text = [string]::Concat('window.STARTER_COVERAGE = ', $json, ';', [Environment]::NewLine)
[IO.File]::WriteAllText([IO.Path]::GetFullPath($OutputPath), $text, [Text.UTF8Encoding]::new($false))
