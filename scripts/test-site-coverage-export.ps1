# Runs against synthetic records; no cloud login, network calls, or deploy.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ('coverage-test-' + [Guid]::NewGuid())
New-Item -Path $root -ItemType Directory | Out-Null
try {
    foreach ($sub in @('catalog','scripts','networking/example/terraform','networking/example/AVM_Terraform','networking/alternate/bicep')) {
        New-Item -Path (Join-Path $root $sub) -ItemType Directory -Force | Out-Null
    }
    foreach ($script in @('read-catalog-entries.ps1','export-site-coverage.ps1')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $script) -Destination (Join-Path $root 'scripts')
    }
    $export = Join-Path $root 'scripts/export-site-coverage.ps1'
    $catalog = Join-Path $root 'catalog/azure-architecture-catalog.yaml'
    $spec = Join-Path $root 'catalog/site-mappings.json'
    $output = Join-Path $root 'coverage.js'
    $source = 'https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke'
    $text = @"
entries:
  - id: record-one
    name: Example Network
    path: networking/example
    source: $source
    verification:
      terraform:
        status: unverified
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
      avm_terraform:
        status: offline_passed
  - id: record-unmapped
    name: NEVER_EXPORT
    path: internal/unmapped
    source: $source
"@
    $mapping = '{"schema":1,"mappings":[{"id":"public-one","catalog_ids":["record-one","record-two","record-alias"],"internalNote":"NEVER_EXPORT"}]}'
    Set-Content -LiteralPath $catalog -Value $text
    Set-Content -LiteralPath $spec -Value $mapping
    Set-Content -LiteralPath (Join-Path $root 'networking/example/terraform/main.tf') -Value 'fixture'
    $avm = Join-Path $root 'networking/example/AVM_Terraform/main.tf'
    Set-Content -LiteralPath $avm -Value 'fixture'
    Set-Content -LiteralPath (Join-Path $root 'networking/alternate/bicep/main.bicep') -Value 'fixture'
    Set-Content -LiteralPath (Join-Path $root 'networking/example/README.md') -Value '# Example'
    $alternateReadme = Join-Path $root 'networking/alternate/README.md'
    Set-Content -LiteralPath $alternateReadme -Value '# Alternate'
    & $export -OutputPath $output
    $js = Get-Content -LiteralPath $output -Raw
    if ($js -match 'NEVER_EXPORT|record-one|internal/unmapped|Historical example title') { throw 'Unexpected catalog fields in the public export.' }
    $payload = $js.Trim() -replace '^window\.STARTER_COVERAGE = ', '' -replace ';$', ''
    $result = @($payload | ConvertFrom-Json)
    if ($result.Count -ne 1 -or $result[0].status -ne 'mapped' -or ($result[0].formats -join ',') -ne 'Bicep,Terraform' -or $result[0].source -cne $source) {
        throw 'Expected two formats for one public mapping.'
    }
    $starters = $result[0].starters
    $baseUrl = 'https://github.com/cterpening/AzureArchitecture/blob/main'
    if ($starters.Count -ne 2 -or ($starters.name -join ',') -cne 'Example Network,Alternate Network' -or
        $starters[0].url -cne "$baseUrl/networking/example/README.md" -or
        $starters[1].url -cne "$baseUrl/networking/alternate/README.md") {
        throw 'Expected a labeled README link for each distinct mapped starter folder.'
    }
    $variants = $result[0].variants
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
    Set-Content -LiteralPath $spec -Value ($mapping.Replace('record-two','missing-id'))
    MustFail 'Unknown or duplicate catalog ID'
    Set-Content -LiteralPath $spec -Value $mapping
    Set-Content -LiteralPath $catalog -Value ($text.Replace('status: offline_passed', 'status: private-note'))
    MustFail 'Unknown public verification status'
    Set-Content -LiteralPath $catalog -Value ($text.Replace($source, 'https://example.com/private'))
    MustFail 'canonical Microsoft Learn'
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
    Remove-Item -LiteralPath (Join-Path $root 'networking/alternate/bicep/main.bicep')
    MustFail 'no recognized entry file'
    Write-Output 'Passed coverage export checks for README links, shared folders, variants, reviewed fields and invalid mappings.'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
}
