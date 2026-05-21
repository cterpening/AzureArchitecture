<#
.SYNOPSIS
    Validate a single AzureSandbox pattern directory.

.DESCRIPTION
    Runs terraform fmt, terraform init (no backend), terraform validate,
    and az bicep build. Cleans up all artifacts on exit.

.PARAMETER PatternDir
    Path to the pattern directory (default: current directory).

.PARAMETER FixFmt
    Apply terraform fmt automatically instead of just checking.

.EXAMPLE
    .\validate-pattern.ps1 networking\hub-spoke-topology
    .\validate-pattern.ps1 industry\gaming-backend -FixFmt
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$PatternDir = ".",
    [switch]$FixFmt
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Continue"

# ── helpers ───────────────────────────────────────────────────────────────────
$OverallFail = $false

function Write-Pass([string]$msg) { Write-Host "  [PASS] $msg" -ForegroundColor Green }
function Write-Fail([string]$msg) { Write-Host "  [FAIL] $msg" -ForegroundColor Red; $script:OverallFail = $true }
function Write-Info([string]$msg) { Write-Host "  $msg" -ForegroundColor DarkGray }

function Remove-Artifacts {
    Write-Info "Cleaning up artifacts..."
    $items = @(
        (Join-Path $AbsDir ".terraform"),
        (Join-Path $AbsDir ".terraform.lock.hcl"),
        (Join-Path $AbsDir "terraform.tfstate"),
        (Join-Path $AbsDir "terraform.tfstate.backup"),
        (Join-Path $AbsDir ".terraform.tfstate.lock.info")
    )
    foreach ($item in $items) {
        if (Test-Path $item) { Remove-Item $item -Recurse -Force -ErrorAction SilentlyContinue }
    }
    # Remove compiled Bicep JSON outputs (keep parameters*.json)
    $bicepDir = Join-Path $AbsDir "bicep"
    if (Test-Path $bicepDir) {
        Get-ChildItem $bicepDir -Recurse -Filter "*.json" |
            Where-Object { $_.Name -notlike "parameters*" } |
            Remove-Item -Force -ErrorAction SilentlyContinue
    }
}

# ── resolve path ──────────────────────────────────────────────────────────────
$AbsDir = Resolve-Path $PatternDir -ErrorAction SilentlyContinue
if (-not $AbsDir) { Write-Host "ERROR: directory not found: $PatternDir" -ForegroundColor Red; exit 1 }
$AbsDir = $AbsDir.Path
$PatternName = Split-Path $AbsDir -Leaf

try {
    Write-Host ""
    Write-Host "Validating: $PatternName" -ForegroundColor Cyan
    Write-Host ("─" * 50) -ForegroundColor Cyan

    # ── pre-flight ────────────────────────────────────────────────────────────
    if (-not (Test-Path (Join-Path $AbsDir "main.tf"))) {
        Write-Host "ERROR: main.tf not found in $AbsDir" -ForegroundColor Red; exit 1
    }
    if (-not (Test-Path (Join-Path $AbsDir "bicep\main.bicep"))) {
        Write-Host "ERROR: bicep\main.bicep not found in $AbsDir" -ForegroundColor Red; exit 1
    }

    Push-Location $AbsDir

    # ── 1. terraform fmt ──────────────────────────────────────────────────────
    if ($FixFmt) {
        $null = terraform fmt -recursive . 2>&1
        if ($LASTEXITCODE -eq 0) { Write-Pass "terraform fmt (applied)" }
        else { Write-Fail "terraform fmt (failed to apply)" }
    } else {
        $null = terraform fmt -check -recursive . 2>&1
        if ($LASTEXITCODE -eq 0) { Write-Pass "terraform fmt -check" }
        else { Write-Fail "terraform fmt -check (run with -FixFmt to auto-fix)" }
    }

    # ── 2. terraform init ─────────────────────────────────────────────────────
    $initOut = terraform init -backend=false -input=false 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Pass "terraform init -backend=false" }
    else {
        Write-Fail "terraform init -backend=false"
        $initOut | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
    }

    # ── 3. terraform validate ─────────────────────────────────────────────────
    $validateOut = terraform validate 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Pass "terraform validate" }
    else {
        Write-Fail "terraform validate"
        $validateOut | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
    }

    # ── 4. az bicep build (main) ──────────────────────────────────────────────
    $bicepMain = Join-Path $AbsDir "bicep\main.bicep"
    $bicepOut  = Join-Path $env:TEMP "bicep-out.json"
    $buildOut  = az bicep build --file $bicepMain --outfile $bicepOut 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Pass "az bicep build bicep\main.bicep"
        Remove-Item $bicepOut -Force -ErrorAction SilentlyContinue
    } else {
        Write-Fail "az bicep build bicep\main.bicep"
        $buildOut | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
    }

    # ── 5. az bicep build (modules) ───────────────────────────────────────────
    $modulesDir = Join-Path $AbsDir "bicep\modules"
    if (Test-Path $modulesDir) {
        foreach ($mod in (Get-ChildItem $modulesDir -Filter "*.bicep")) {
            $modOut  = Join-Path $env:TEMP "bicep-mod-out.json"
            $modBuild = az bicep build --file $mod.FullName --outfile $modOut 2>&1
            if ($LASTEXITCODE -eq 0) {
                Write-Pass "az bicep build modules\$($mod.Name)"
                Remove-Item $modOut -Force -ErrorAction SilentlyContinue
            } else {
                Write-Fail "az bicep build modules\$($mod.Name)"
                $modBuild | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
            }
        }
    }

} finally {
    Pop-Location -ErrorAction SilentlyContinue
    Remove-Artifacts
}

# ── summary ───────────────────────────────────────────────────────────────────
Write-Host ""
if (-not $OverallFail) {
    Write-Host "Result: PASS — $PatternName" -ForegroundColor Green
    exit 0
} else {
    Write-Host "Result: FAIL — $PatternName" -ForegroundColor Red
    exit 1
}
