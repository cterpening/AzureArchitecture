#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Scans all Terraform patterns in AzureSandbox for CAF compliance.

.DESCRIPTION
    For each pattern directory (containing a main.tf), checks:
      - All 6 mandatory CAF tags present (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification)
      - Managed identity in use (system_assigned or user_assigned identity block, or azurerm_user_assigned_identity resource)
      - At least one azurerm_monitor_diagnostic_setting resource present
    Writes a markdown compliance table to scripts/caf-scan-report.md.

.PARAMETER RootPath
    Root of the AzureSandbox repo. Defaults to the parent of the scripts/ directory.

.PARAMETER OutputPath
    Path for the generated report. Defaults to scripts/caf-scan-report.md.

.EXAMPLE
    ./scripts/caf-scan.ps1
    ./scripts/caf-scan.ps1 -RootPath C:\src\AzureSandbox
#>
param(
    [string]$RootPath   = (Split-Path $PSScriptRoot -Parent),
    [string]$OutputPath = (Join-Path $PSScriptRoot "caf-scan-report.md")
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ---------------------------------------------------------------------------
# Mandatory CAF tags
# ---------------------------------------------------------------------------
$RequiredTags = @(
    "Environment",
    "Workload",
    "ManagedBy",
    "Owner",
    "CostCenter",
    "DataClassification"
)

# Categories that are actual workload patterns (skip catalog/, scripts/, _archive/, _template/, .bob/, .claude/)
$ExcludedDirs = @(".bob", ".claude", "catalog", "scripts", "_archive", "_template")

# ---------------------------------------------------------------------------
# Helper — read all .tf content for a pattern directory (excluding .terraform)
# ---------------------------------------------------------------------------
function Get-TfContent {
    param([string]$PatternDir)
    Get-ChildItem -Path $PatternDir -Filter "*.tf" -Recurse |
        Where-Object { $_.FullName -notlike "*\.terraform*" } |
        ForEach-Object { Get-Content $_.FullName -Raw } |
        Out-String
}

# ---------------------------------------------------------------------------
# Check tags — look in locals.tf and variables.tf
# ---------------------------------------------------------------------------
function Test-Tags {
    param([string]$PatternDir, [string[]]$Tags)

    # Tags may live in locals.tf, variables.tf, or main.tf — check all three
    $tfFiles = Get-ChildItem -Path $PatternDir -Filter "*.tf" |
        Where-Object { $_.Name -in @("locals.tf", "variables.tf", "main.tf") -and $_.FullName -notlike "*\.terraform*" }

    $content = ($tfFiles | ForEach-Object { Get-Content $_.FullName -Raw }) -join "`n"

    [string[]]$missing = @()
    foreach ($tag in $Tags) {
        # Match  Environment = ... or "Environment" = ...  anywhere in locals/variables
        if ($content -notmatch "$tag\s*=") {
            $missing += $tag
        }
    }
    return ,$missing
}

# ---------------------------------------------------------------------------
# Check managed identity
# ---------------------------------------------------------------------------
function Test-ManagedIdentity {
    param([string]$Content)

    # identity block with type = "SystemAssigned" or "UserAssigned"
    if ($Content -match 'identity\s*\{[^}]*type\s*=\s*"(SystemAssigned|UserAssigned|SystemAssigned,\s*UserAssigned)') { return $true }
    # standalone user assigned identity resource
    if ($Content -match 'resource\s+"azurerm_user_assigned_identity"') { return $true }
    return $false
}

# ---------------------------------------------------------------------------
# Check diagnostic settings
# ---------------------------------------------------------------------------
function Test-DiagnosticSettings {
    param([string]$Content)
    return $Content -match 'resource\s+"azurerm_monitor_diagnostic_setting"'
}

# ---------------------------------------------------------------------------
# Discover pattern directories — any folder directly under a category that
# contains a main.tf (not nested deeper than one level inside the category)
# ---------------------------------------------------------------------------
$CategoryDirs = Get-ChildItem -Path $RootPath -Directory |
    Where-Object { $_.Name -notin $ExcludedDirs }

$Patterns = @()
foreach ($cat in $CategoryDirs) {
    Get-ChildItem -Path $cat.FullName -Directory | ForEach-Object {
        $mainTf = Join-Path $_.FullName "main.tf"
        if (Test-Path $mainTf) {
            $Patterns += [PSCustomObject]@{
                Category   = $cat.Name
                Slug       = $_.Name
                PatternDir = $_.FullName
                RelPath    = "$($cat.Name)/$($_.Name)"
            }
        }
    }
}

Write-Host "Found $($Patterns.Count) patterns to scan..." -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# Scan each pattern
# ---------------------------------------------------------------------------
$Results = @()
$i = 0
foreach ($p in $Patterns | Sort-Object RelPath) {
    $i++
    Write-Progress -Activity "Scanning patterns" -Status $p.RelPath -PercentComplete (($i / $Patterns.Count) * 100)

    $tfContent    = Get-TfContent -PatternDir $p.PatternDir
    $missingTags  = Test-Tags     -PatternDir $p.PatternDir -Tags $RequiredTags
    $hasIdentity  = Test-ManagedIdentity    -Content $tfContent
    $hasDiag      = Test-DiagnosticSettings -Content $tfContent

    $tagStatus  = if ($missingTags.Count -eq 0) { "✅" } else { "❌ missing: $($missingTags -join ', ')" }
    $idStatus   = if ($hasIdentity) { "✅" } else { "⚠️ none" }
    $diagStatus = if ($hasDiag)     { "✅" } else { "⚠️ none" }

    $allPass = ($missingTags.Count -eq 0) -and $hasIdentity -and $hasDiag
    $overall = if ($allPass) { "✅" } else { "⚠️" }

    $Results += [PSCustomObject]@{
        Pattern          = $p.RelPath
        Overall          = $overall
        Tags             = $tagStatus
        ManagedIdentity  = $idStatus
        DiagSettings     = $diagStatus
        MissingTagsList  = $missingTags
    }
}
Write-Progress -Activity "Scanning patterns" -Completed

# ---------------------------------------------------------------------------
# Build summary stats
# ---------------------------------------------------------------------------
$totalCount    = @($Results).Count
$passCount     = @($Results | Where-Object { $_.Overall -eq "✅" }).Count
$tagFailCount  = @($Results | Where-Object { $_.Tags -like "❌*" }).Count
$idFailCount   = @($Results | Where-Object { $_.ManagedIdentity -ne "✅" }).Count
$diagFailCount = @($Results | Where-Object { $_.DiagSettings -ne "✅" }).Count

$passPercent = [math]::Round(($passCount / $totalCount) * 100, 1)

# ---------------------------------------------------------------------------
# Write report
# ---------------------------------------------------------------------------
$date = Get-Date -Format "yyyy-MM-dd"
$lines = @()
$lines += "# CAF Compliance Scan Report"
$lines += ""
$lines += "**Generated:** $date  "
$lines += "**Patterns scanned:** $totalCount  "
$lines += "**Fully compliant:** $passCount / $totalCount ($passPercent%)  "
$lines += ""
$lines += "---"
$lines += ""
$lines += "## Summary"
$lines += ""
$lines += "| Check | Passing | Failing |"
$lines += "|---|---|---|"
$lines += "| All 6 CAF tags | $($totalCount - $tagFailCount) | $tagFailCount |"
$lines += "| Managed identity | $($totalCount - $idFailCount) | $idFailCount |"
$lines += "| Diagnostic settings | $($totalCount - $diagFailCount) | $diagFailCount |"
$lines += ""
$lines += "---"
$lines += ""
$lines += "## Per-Pattern Results"
$lines += ""
$lines += "| Pattern | Overall | Tags | Managed Identity | Diagnostic Settings |"
$lines += "|---|---|---|---|---|"

foreach ($r in $Results) {
    $lines += "| ``$($r.Pattern)`` | $($r.Overall) | $($r.Tags) | $($r.ManagedIdentity) | $($r.DiagSettings) |"
}

$lines += ""
$lines += "---"
$lines += ""
$lines += "## Gaps Detail"
$lines += ""

$gaps = @($Results | Where-Object { $_.Overall -ne "✅" })
if ($gaps.Count -eq 0) {
    $lines += "_No gaps found — all patterns fully compliant._"
} else {
    $lines += "### Tag Gaps"
    $lines += ""
    $tagGaps = @($Results | Where-Object { $_.Tags -like "❌*" })
    if ($tagGaps.Count -eq 0) {
        $lines += "_None._"
    } else {
        $lines += "| Pattern | Missing Tags |"
        $lines += "|---|---|"
        foreach ($r in $tagGaps) {
            $lines += "| ``$($r.Pattern)`` | $($r.Tags -replace '^❌ missing: ', '') |"
        }
    }
    $lines += ""
    $lines += "### No Managed Identity"
    $lines += ""
    $idGaps = @($Results | Where-Object { $_.ManagedIdentity -ne "✅" })
    if ($idGaps.Count -eq 0) {
        $lines += "_None._"
    } else {
        foreach ($r in $idGaps) { $lines += "- ``$($r.Pattern)``" }
    }
    $lines += ""
    $lines += "### No Diagnostic Settings"
    $lines += ""
    $diagGaps = @($Results | Where-Object { $_.DiagSettings -ne "✅" })
    if ($diagGaps.Count -eq 0) {
        $lines += "_None._"
    } else {
        foreach ($r in $diagGaps) { $lines += "- ``$($r.Pattern)``" }
    }
}

$lines += ""
$lines += "---"
$lines += ""
$lines += "_Generated by ``scripts/caf-scan.ps1``. Re-run after any Terraform changes to refresh._"

$lines | Set-Content -Path $OutputPath -Encoding UTF8
Write-Host "Report written to: $OutputPath" -ForegroundColor Green
Write-Host "$passCount / $totalCount patterns fully compliant ($passPercent%)" -ForegroundColor $(if ($passPercent -ge 90) { "Green" } elseif ($passPercent -ge 70) { "Yellow" } else { "Red" })
