#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Proxies the four universal CAF variables through locals.tf so that
    resource files reference local.* instead of var.* directly.

    Variables proxied:
      var.environment        -> local.environment
      var.location           -> local.location
      var.log_retention_days -> local.log_retention_days
      var.tags / var.common_tags -> left as-is (tags already in locals as
                                   local.tags / local.common_tags)

    For each pattern:
      1. Adds the missing local keys to locals.tf (idempotent)
      2. Replaces var.environment / var.location / var.log_retention_days
         with local.* in every .tf file except locals.tf and variables.tf
      3. Commits and pushes if -CommitAndPush is set

.PARAMETER Pattern
    Single pattern path e.g. "data/azure-databricks".
    Omit to run against all patterns.

.PARAMETER CommitAndPush
    git add / commit / push after each pattern.

.PARAMETER DryRun
    Show what would change without writing or committing.

.EXAMPLE
    # Single pattern, dry run
    pwsh -File scripts/locals-proxy.ps1 -Pattern data/azure-databricks -DryRun

    # All patterns, commit+push each
    pwsh -File scripts/locals-proxy.ps1 -CommitAndPush
#>
param(
    [string]$Pattern = "",
    [switch]$CommitAndPush,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

# ── helpers ────────────────────────────────────────────────────────────────────
function Write-Ok  ([string]$m) { Write-Host "  [ok] $m"    -ForegroundColor Green  }
function Write-Skip([string]$m) { Write-Host "  [--] $m"    -ForegroundColor DarkGray }
function Write-Chg ([string]$m) { Write-Host "  [~]  $m"    -ForegroundColor Cyan   }

# ── discover patterns ──────────────────────────────────────────────────────────
if ($Pattern -ne "") {
    $dirs = @($Pattern -replace '/', [System.IO.Path]::DirectorySeparatorChar)
} else {
    $dirs = Get-ChildItem -Path . -Recurse -Filter "variables.tf" |
        Where-Object { $_.DirectoryName -notmatch '\\scripts' -and $_.DirectoryName -notmatch '\\_template' } |
        ForEach-Object { $_.DirectoryName.Replace("$PWD\", "").Replace("\", "/") } |
        Sort-Object
}

$total   = 0
$changed = 0
$skipped = 0

foreach ($p in $dirs) {
    $dir       = $p -replace '/', [System.IO.Path]::DirectorySeparatorChar
    $localsPath = Join-Path $dir "locals.tf"

    if (-not (Test-Path $localsPath)) {
        Write-Skip "$p (no locals.tf)"
        $skipped++
        continue
    }

    $total++
    $localsRaw  = Get-Content $localsPath -Raw
    $patternDirty = $false

    # ── 1. ensure local keys exist in locals.tf ──────────────────────────────
    $localsNew = $localsRaw

    # If there is no locals{} block at all, prepend one
    if ($localsNew -notmatch '(?m)^locals\s*\{') {
        $localsNew = "locals {`n  environment        = var.environment`n  location           = var.location`n  log_retention_days = var.log_retention_days`n}`n`n" + $localsNew
        $patternDirty = $true
    } else {
        # local.environment
        if ($localsNew -notmatch '\benvironment\s*=\s*var\.environment') {
            $inject = "`$1`n  environment        = var.environment"
            $localsNew = $localsNew -replace '(locals\s*\{)', $inject
            $patternDirty = $true
        }

        # local.location
        if ($localsNew -notmatch '\blocation\s*=\s*var\.location') {
            $inject = "`$1`n  location           = var.location"
            $localsNew = $localsNew -replace '(locals\s*\{)', $inject
            $patternDirty = $true
        }

        # local.log_retention_days
        if ($localsNew -notmatch '\blog_retention_days\s*=\s*var\.log_retention_days') {
            $inject = "`$1`n  log_retention_days = var.log_retention_days"
            $localsNew = $localsNew -replace '(locals\s*\{)', $inject
            $patternDirty = $true
        }
    }

    # ── 2. replace var.* in every resource file ──────────────────────────────
    $tfFiles = Get-ChildItem $dir -Filter "*.tf" |
        Where-Object { $_.Name -notin @("locals.tf", "variables.tf", "main.tf") }

    $fileChanges = @{}

    foreach ($f in $tfFiles) {
        $raw = Get-Content $f.FullName -Raw
        $new = $raw

        $new = $new -replace '\bvar\.environment\b',        'local.environment'
        $new = $new -replace '\bvar\.location\b',           'local.location'
        $new = $new -replace '\bvar\.log_retention_days\b', 'local.log_retention_days'

        if ($new -ne $raw) {
            $fileChanges[$f.FullName] = $new
            $patternDirty = $true
        }
    }

    if (-not $patternDirty) {
        Write-Skip $p
        $skipped++
        continue
    }

    $changed++

    if ($DryRun) {
        Write-Host "`n=== $p ===" -ForegroundColor Yellow
        if ($localsNew -ne $localsRaw) {
            Write-Host "  locals.tf — would add proxy keys" -ForegroundColor Cyan
        }
        foreach ($kv in $fileChanges.GetEnumerator()) {
            $fname = Split-Path $kv.Key -Leaf
            $nDiff = ([regex]::Matches($kv.Value, 'local\.(environment|location|log_retention_days)').Count)
            Write-Host "  $fname — $nDiff substitution(s)" -ForegroundColor Cyan
        }
        continue
    }

    # ── write locals.tf ───────────────────────────────────────────────────────
    if ($localsNew -ne $localsRaw) {
        [System.IO.File]::WriteAllText(
            (Resolve-Path $localsPath).Path,
            $localsNew,
            [System.Text.Encoding]::UTF8
        )
        Write-Chg "$p/locals.tf"
    }

    # ── write resource files ──────────────────────────────────────────────────
    foreach ($kv in $fileChanges.GetEnumerator()) {
        [System.IO.File]::WriteAllText($kv.Key, $kv.Value, [System.Text.Encoding]::UTF8)
        Write-Chg "$p/$(Split-Path $kv.Key -Leaf)"
    }

    Write-Ok $p

    # ── commit + push ─────────────────────────────────────────────────────────
    if ($CommitAndPush) {
        git add "$dir/"
        git commit -m "refactor: proxy var.environment/location/log_retention_days through locals ($p)"
        git push origin main
        Write-Host "  [pushed] $p" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host "Done — $total patterns evaluated, $changed updated, $skipped skipped." -ForegroundColor Cyan
