#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Checks all source: URLs in catalog/azure-architecture-catalog.yaml for HTTP 200.

.DESCRIPTION
    Reads every entry with a non-empty source URL, sends an HTTP HEAD request,
    and reports any that return a non-200 status or fail to connect.
    Writes a markdown report to scripts/catalog-coverage-report.md.

.PARAMETER CatalogPath
    Path to azure-architecture-catalog.yaml. Defaults to catalog/ under repo root.

.PARAMETER OutputPath
    Path for the generated report. Defaults to scripts/catalog-coverage-report.md.

.PARAMETER ThrottleMs
    Milliseconds to wait between HTTP requests (default 200) to avoid rate-limiting.

.EXAMPLE
    ./scripts/check-catalog-coverage.ps1
    ./scripts/check-catalog-coverage.ps1 -ThrottleMs 500
#>
param(
    [string]$CatalogPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "catalog/azure-architecture-catalog.yaml"),
    [string]$OutputPath  = (Join-Path $PSScriptRoot "catalog-coverage-report.md"),
    [int]$ThrottleMs     = 200
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if (-not (Test-Path $CatalogPath)) {
    Write-Error "Catalog not found: $CatalogPath"
    exit 1
}

# ---------------------------------------------------------------------------
# Parse catalog — extract id, name, slug, source
# ---------------------------------------------------------------------------
$raw     = Get-Content $CatalogPath -Raw
$entries = [System.Collections.Generic.List[PSCustomObject]]::new()

# Simple line-by-line state machine — avoids requiring a YAML module
$current = @{}
foreach ($line in ($raw -split "`n")) {
    if ($line -match '^\s*-\s+id:\s*(\d+)') {
        if ($current.Count -gt 0) { $entries.Add([PSCustomObject]$current) }
        $current = @{ id = [int]$Matches[1]; name = ""; slug = ""; source = "" }
    } elseif ($line -match '^\s+name:\s+"?([^"]+)"?\s*$') {
        $current.name   = $Matches[1].Trim()
    } elseif ($line -match '^\s+slug:\s+(\S+)') {
        $current.slug   = $Matches[1].Trim()
    } elseif ($line -match '^\s+source:\s+"?([^"#]+)"?') {
        $current.source = $Matches[1].Trim().TrimEnd('"')
    }
}
if ($current.Count -gt 0) { $entries.Add([PSCustomObject]$current) }

$total       = @($entries).Count
$withUrl     = @($entries | Where-Object { $_.source -ne "" -and $_.source -ne "null" })
$withoutUrl  = @($entries | Where-Object { $_.source -eq "" -or $_.source -eq "null" })

Write-Host "Catalog entries:      $total"
Write-Host "Entries with URL:     $($withUrl.Count)"
Write-Host "Entries without URL:  $($withoutUrl.Count)"
Write-Host ""

# ---------------------------------------------------------------------------
# Check each URL
# ---------------------------------------------------------------------------
$results = [System.Collections.Generic.List[PSCustomObject]]::new()

$i = 0
foreach ($entry in $withUrl) {
    $i++
    Write-Progress -Activity "Checking URLs" -Status "$i / $($withUrl.Count): $($entry.source)" `
        -PercentComplete (($i / $withUrl.Count) * 100)

    $status = "UNKNOWN"
    $code   = 0
    try {
        $resp   = Invoke-WebRequest -Uri $entry.source -Method Head -UseBasicParsing `
                    -TimeoutSec 10 -ErrorAction Stop
        $code   = $resp.StatusCode
        $status = if ($code -eq 200) { "OK" } else { "HTTP $code" }
    } catch {
        $msg    = $_.Exception.Message
        $code   = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
        $status = if ($code -gt 0) { "HTTP $code" } else { "ERROR: $($msg -replace '`n',' ')" }
    }

    $results.Add([PSCustomObject]@{
        Id     = $entry.id
        Name   = $entry.name
        Slug   = $entry.slug
        Url    = $entry.source
        Status = $status
        Ok     = ($status -eq "OK")
    })

    Start-Sleep -Milliseconds $ThrottleMs
}
Write-Progress -Activity "Checking URLs" -Completed

# ---------------------------------------------------------------------------
# Build report
# ---------------------------------------------------------------------------
$okCount      = @($results | Where-Object { $_.Ok }).Count
$brokenCount  = @($results | Where-Object { -not $_.Ok }).Count
$brokenItems  = @($results | Where-Object { -not $_.Ok })

$date  = Get-Date -Format "yyyy-MM-dd"
$lines = @()
$lines += "# Catalog Coverage Report"
$lines += ""
$lines += "**Generated:** $date  "
$lines += "**Catalog entries:** $total  "
$lines += "**Entries with source URL:** $($withUrl.Count)  "
$lines += "**URLs checked:** $($results.Count)  "
$lines += "**OK (HTTP 200):** $okCount  "
$lines += "**Broken / unreachable:** $brokenCount  "
$lines += ""
$lines += "---"
$lines += ""

if ($brokenCount -eq 0) {
    $lines += "_All $okCount source URLs returned HTTP 200. No broken links found._"
} else {
    $lines += "## ⚠️ Broken or unreachable URLs ($brokenCount)"
    $lines += ""
    $lines += "| ID | Pattern | Status | URL |"
    $lines += "|---|---|---|---|"
    foreach ($r in $brokenItems) {
        $lines += "| $($r.Id) | ``$($r.Slug)`` | $($r.Status) | $($r.Url) |"
    }
    $lines += ""
}

$lines += "## Entries without a source URL ($($withoutUrl.Count))"
$lines += ""
if ($withoutUrl.Count -eq 0) {
    $lines += "_All entries have a source URL._"
} else {
    $lines += "| ID | Pattern |"
    $lines += "|---|---|"
    foreach ($e in $withoutUrl) {
        $lines += "| $($e.id) | ``$($e.slug)`` |"
    }
}
$lines += ""
$lines += "---"
$lines += ""
$lines += "_Generated by ``scripts/check-catalog-coverage.ps1``. Re-run quarterly or after catalog changes._"

$lines | Set-Content -Path $OutputPath -Encoding UTF8
Write-Host ""
Write-Host "Report written to: $OutputPath" -ForegroundColor Green
Write-Host "OK: $okCount  Broken: $brokenCount  No URL: $($withoutUrl.Count)" -ForegroundColor $(if ($brokenCount -eq 0) { "Green" } else { "Yellow" })

if ($brokenCount -gt 0) { exit 1 }
