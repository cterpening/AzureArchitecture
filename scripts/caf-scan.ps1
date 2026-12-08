#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Scan Terraform starters for the repository's CAF source checks.
.DESCRIPTION
    Writes a Markdown report. Use -FailOnGap to return a failure when any
    applicable tag, identity or diagnostic check is missing.
#>
param(
    [string]$RootPath = (Split-Path $PSScriptRoot -Parent),
    [string]$OutputPath = (Join-Path $PSScriptRoot "caf-scan-report.md"),
    [switch]$FailOnGap
)
$ErrorActionPreference = "Stop"
$python = if (Get-Command python -ErrorAction SilentlyContinue) { "python" } else { "python3" }
$scanArgs = @((Join-Path $PSScriptRoot "caf_check.py"), "scan", "--root", $RootPath, "--report", $OutputPath)
if ($FailOnGap) { $scanArgs += "--fail-on-gap" }
& $python @scanArgs
if ($LASTEXITCODE -ne 0) { throw "CAF scan failed. See $OutputPath for results." }
