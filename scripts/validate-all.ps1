<#
.SYNOPSIS
    Validate all AzureSandbox patterns.

.DESCRIPTION
    Discovers every directory containing main.tf under known category folders
    and runs validate-pattern.ps1 for each. Prints a summary table.

.PARAMETER FixFmt
    Pass through to validate-pattern.ps1 to auto-apply terraform fmt.

.EXAMPLE
    .\validate-all.ps1
    .\validate-all.ps1 -FixFmt
#>
[CmdletBinding()]
param(
    [switch]$FixFmt
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Continue"

# ── resolve paths ─────────────────────────────────────────────────────────────
$ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot   = Split-Path -Parent $ScriptDir
$ValidateScript = Join-Path $ScriptDir "validate-pattern.ps1"

if (-not (Test-Path $ValidateScript)) {
    Write-Host "ERROR: validate-pattern.ps1 not found at $ValidateScript" -ForegroundColor Red
    exit 1
}

# ── discover patterns ─────────────────────────────────────────────────────────
$Categories = @("integration","web","compute","networking","data","devops","ai-ml","database","industry","hybrid")
$PatternDirs = [System.Collections.Generic.List[string]]::new()

foreach ($cat in $Categories) {
    $catDir = Join-Path $RepoRoot $cat
    if (-not (Test-Path $catDir)) { continue }
    Get-ChildItem $catDir -Recurse -Depth 2 -Filter "main.tf" | ForEach-Object {
        $dir = $_.DirectoryName
        if (Test-Path (Join-Path $dir "bicep\main.bicep")) {
            $PatternDirs.Add($dir)
        }
    }
}

$Total = $PatternDirs.Count

Write-Host ""
Write-Host "AzureSandbox — Validate All Patterns" -ForegroundColor Cyan
Write-Host ("═" * 50) -ForegroundColor Cyan
Write-Host "Found $Total patterns to validate" -ForegroundColor DarkGray
Write-Host ""

# ── run validation ────────────────────────────────────────────────────────────
$Results = [ordered]@{}
$PassCount = 0
$FailCount = 0

foreach ($dir in $PatternDirs) {
    $name = Split-Path $dir -Leaf
    if ($FixFmt) {
        & pwsh -NoProfile -File $ValidateScript $dir -FixFmt
    } else {
        & pwsh -NoProfile -File $ValidateScript $dir
    }
    if ($LASTEXITCODE -eq 0) {
        $Results[$name] = "PASS"
        $PassCount++
    } else {
        $Results[$name] = "FAIL"
        $FailCount++
    }
    Write-Host ""
}

# ── summary table ─────────────────────────────────────────────────────────────
Write-Host ("═" * 50) -ForegroundColor Cyan
Write-Host "Summary" -ForegroundColor Cyan
Write-Host ("─" * 50) -ForegroundColor Cyan
Write-Host ("{0,-45} {1}" -f "Pattern", "Result")
Write-Host ("{0,-45} {1}" -f ("─" * 45), "──────")

$Results.GetEnumerator() | Sort-Object Name | ForEach-Object {
    $color = if ($_.Value -eq "PASS") { "Green" } else { "Red" }
    Write-Host ("{0,-45} " -f $_.Key) -NoNewline
    Write-Host $_.Value -ForegroundColor $color
}

Write-Host ""
Write-Host ("─" * 50) -ForegroundColor Cyan
Write-Host ("Total: $Total  |  ") -NoNewline
Write-Host ("Pass: $PassCount") -ForegroundColor Green -NoNewline
Write-Host ("  |  ") -NoNewline
Write-Host ("Fail: $FailCount") -ForegroundColor Red
Write-Host ""

if ($FailCount -eq 0) { exit 0 } else { exit 1 }
