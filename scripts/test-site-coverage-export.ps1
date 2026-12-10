# Runs against synthetic records; no cloud login, network calls, or deploy.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ('coverage-test-' + [Guid]::NewGuid())
New-Item -Path $root -ItemType Directory | Out-Null
try {
    foreach ($sub in @('catalog','scripts','networking/example/terraform','networking/example/AVM_Terraform','networking/alternate/terraform','networking/alternate/bicep')) {
        New-Item -Path (Join-Path $root $sub) -ItemType Directory -Force | Out-Null
    }
    foreach ($script in @('read-catalog-entries.ps1','export-site-coverage.ps1')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $script) -Destination (Join-Path $root 'scripts')
    }
    $export = Join-Path $root 'scripts/export-site-coverage.ps1'
    $catalog = Join-Path $root 'catalog/azure-architecture-catalog.yaml'
    $spec = Join-Path $root 'catalog/site-mappings.json'
    $inventoryPath = Join-Path $root 'catalog/architecture-center-inventory.json'
    $output = Join-Path $root 'coverage.js'
    $source = 'https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke'
    $guidance = 'https://learn.microsoft.com/en-us/azure/architecture/networking/guide/reviewed-example'
    $text = @"
entries:
  - id: record-one
    name: Example Network
    path: networking/example
    source: $source
    verification:
      terraform:
        status: offline_passed
      avm_terraform:
        status: offline_passed
        checks: NEVER_EXPORT
  - id: record-two
    name: Alternate Network
    path: networking/alternate
    source:
      article_url: $source
  - id: record-alias
    name: Historical example title
    path: networking/example
    source: $source
    verification:
      terraform:
        status: offline_passed
      avm_terraform:
        status: offline_passed
  - id: record-unmapped
    name: NEVER_EXPORT
    path: internal/unmapped
    source: $source
"@
    $aliases = '{"schema":2,"aliases":[{"article_id":"article-one","public_id":"public-one"}]}'
    $inventory = @"
{"schema_version":1,"articles":[
    {"id":"article-one","kind":"architecture","title":"Example architecture","url":"$source","implementation":"catalog_mapped","catalog_ids":["record-one","record-two","record-alias"],"scenario_review":{"outcome":"verified_infrastructure_subset","assessment":"Peering was tested locally.","internal":"NEVER_EXPORT"}},
    {"id":"guide-two","kind":"guidance","title":"Reviewed guidance","url":"$guidance","implementation":"guidance_mapped","catalog_ids":["record-two"]},
    {"id":"related-only","kind":"architecture","url":"NEVER_EXPORT","implementation":"planned","catalog_ids":[],"scenario_review":{"candidate_paths":["networking/example"]}},
    {"id":"unmapped","kind":"guidance","url":"NEVER_EXPORT","implementation":"not_applicable","catalog_ids":[]}
]}
"@
    Set-Content -LiteralPath $catalog -Value $text
    Set-Content -LiteralPath $spec -Value $aliases
    Set-Content -LiteralPath $inventoryPath -Value $inventory
    Set-Content -LiteralPath (Join-Path $root 'networking/example/terraform/main.tf') -Value 'fixture'
    $avm = Join-Path $root 'networking/example/AVM_Terraform/main.tf'
    Set-Content -LiteralPath $avm -Value 'fixture'
    $alternateTerraform = Join-Path $root 'networking/alternate/terraform/main.tf'
    Set-Content -LiteralPath $alternateTerraform -Value 'fixture'
    Set-Content -LiteralPath (Join-Path $root 'networking/alternate/bicep/main.bicep') -Value 'fixture'
    Set-Content -LiteralPath (Join-Path $root 'networking/example/README.md') -Value '# Example'
    $alternateReadme = Join-Path $root 'networking/alternate/README.md'
    Set-Content -LiteralPath $alternateReadme -Value '# Alternate'
    & $export -OutputPath $output
    $js = Get-Content -LiteralPath $output -Raw
    if ($js -match 'NEVER_EXPORT|record-one|internal/unmapped|Historical example title') { throw 'Unexpected catalog fields in the public export.' }
    $payload = $js.Trim() -replace '^window\.STARTER_COVERAGE = ', '' -replace ';$', ''
    $result = @($payload | ConvertFrom-Json)
    $mapping = $result | Where-Object id -CEQ 'public-one'
    $guide = $result | Where-Object id -CEQ 'guide-two'
    if ($result.Count -ne 2 -or $mapping.status -ne 'mapped' -or ($mapping.formats -join ',') -ne 'Bicep,Terraform' -or
        $mapping.source -cne $source -or $mapping.kind -cne 'architecture' -or $mapping.title -cne 'Example architecture') {
        throw 'Expected reviewed architecture with stable public ID, title and two formats.'
    }
    if ($guide.source -cne $guidance -or $guide.kind -cne 'guidance' -or $guide.title -cne 'Reviewed guidance' -or
        $guide.starters.Count -ne 1 -or $guide.starters[0].name -cne 'Alternate Network') {
        throw 'Expected reviewed guidance at its own URL, independent of the catalog source.'
    }
    $starters = $mapping.starters
    if ($mapping.scope -cne 'Peering was tested locally.') { throw 'Missing implementation scope for a reviewed subset.' }
    $baseUrl = 'https://github.com/cterpening/AzureArchitecture/blob/main'
    if ($starters.Count -ne 2 -or ($starters.name -join ',') -cne 'Example Network,Alternate Network' -or
        $starters[0].url -cne "$baseUrl/networking/example/README.md" -or
        $starters[1].url -cne "$baseUrl/networking/alternate/README.md") {
        throw 'Expected a labeled README link for each distinct mapped starter folder.'
    }
    $variants = $mapping.variants
    if (($variants.id -join ',') -cne 'terraform,bicep,avm_terraform' -or
        ($variants.verification -join ',') -cne 'unverified,unverified,offline_passed') {
        throw 'Expected three independent verification results and no AVM Bicep entry.'
    }
    function MustFail([string]$Message) {
        $failed = $false
        try { & $export -OutputPath $output } catch { $failed = $_.Exception.Message -like "*$Message*" }
        if (-not $failed) { throw "Expected failure: $Message" }
        if ((Get-Content -LiteralPath $output -Raw) -cne $js) { throw 'A failed export replaced the known good asset.' }
    }
    Set-Content -LiteralPath $inventoryPath -Value ($inventory.Replace('record-two','missing-id'))
    MustFail 'Unknown or duplicate catalog ID'
    Set-Content -LiteralPath $inventoryPath -Value ($inventory.Replace($guidance, $source))
    MustFail 'two public IDs'
    Set-Content -LiteralPath $inventoryPath -Value ($inventory.Replace($source, 'https://example.com/private'))
    MustFail 'canonical Microsoft Learn'
    Set-Content -LiteralPath $inventoryPath -Value $inventory
    Set-Content -LiteralPath $spec -Value ($aliases.Replace('article-one','related-only'))
    MustFail 'unmapped article'
    Set-Content -LiteralPath $spec -Value ($aliases.Replace('public-one','guide-two'))
    MustFail 'unique lowercase slug'
    Set-Content -LiteralPath $spec -Value $aliases
    Set-Content -LiteralPath $catalog -Value ($text.Replace('status: offline_passed', 'status: private-note'))
    MustFail 'Unknown public verification status'
    Set-Content -LiteralPath $catalog -Value ($text.Replace('networking/alternate', '../alternate'))
    MustFail 'Unsafe catalog folder'
    Set-Content -LiteralPath $catalog -Value $text
    Remove-Item -LiteralPath $alternateReadme
    MustFail 'requires a README.md'
    Set-Content -LiteralPath $alternateReadme -Value '# Alternate'
    Remove-Item -LiteralPath $avm
    MustFail 'verified variant has no recognized entry file'
    Set-Content -LiteralPath $avm -Value 'fixture'
    # Only the native Terraform implementation directory counts for a reviewed mapping.
    Set-Content -LiteralPath (Join-Path $root 'networking/alternate/main.tf') -Value 'fixture'
    Remove-Item -LiteralPath $alternateTerraform
    Remove-Item -LiteralPath (Join-Path $root 'networking/alternate/bicep/main.bicep')
    MustFail 'no recognized entry file'
    Write-Output 'Passed coverage export checks for reviewed architecture and guidance, unmapped articles, stable public IDs, README links and implementation variants.'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
}
