#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Adds optional enable_monitoring variable to Terraform patterns.
    
    For patterns with existing monitoring.tf:
      - Wraps every resource block with count = var.enable_monitoring ? 1 : 0
      - Fixes .id references to [0].id inside monitoring.tf
      - Appends enable_monitoring variable to variables.tf
      
    For patterns WITHOUT monitoring.tf:
      - Creates a minimal monitoring.tf with Log Analytics + diag setting gated by enable_monitoring
      - Appends enable_monitoring + log_retention_days variables to variables.tf
#>

param(
    [string[]]$Patterns,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Add-EnableMonitoringVariable {
    param([string]$VarFile)
    
    $content = Get-Content $VarFile -Raw
    if ($content -match 'variable\s+"enable_monitoring"') {
        Write-Host "    [skip] enable_monitoring already in $VarFile"
        return
    }
    
    $block = @'

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

'@
    Add-Content -Path $VarFile -Value $block
    Write-Host "    [+] Added enable_monitoring to $VarFile"
}

function Add-LogRetentionVariable {
    param([string]$VarFile)
    
    $content = Get-Content $VarFile -Raw
    if ($content -match 'variable\s+"log_retention_days"') { return }
    
    $block = @'

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}

'@
    Add-Content -Path $VarFile -Value $block
    Write-Host "    [+] Added log_retention_days to $VarFile"
}

function Wrap-MonitoringTf {
    param([string]$MonitoringFile)
    
    $lines  = Get-Content $MonitoringFile
    $output = [System.Collections.Generic.List[string]]::new()
    $inBlock = $false
    $depth   = 0
    $i       = 0

    while ($i -lt $lines.Count) {
        $line = $lines[$i]

        # Detect start of a resource or data block at top level
        if (-not $inBlock -and $line -match '^resource\s+"') {
            $output.Add("count = var.enable_monitoring ? 1 : 0  # CAF optional" )
            # Will insert count as first attribute inside the block
            $output.Add($line)
            $inBlock = $true
            $depth   = 0
            # Count opening brace if on same line
            $opens  = ($line.ToCharArray() | Where-Object { $_ -eq '{' }).Count
            $closes = ($line.ToCharArray() | Where-Object { $_ -eq '}' }).Count
            $depth += $opens - $closes
            $i++
            
            # Insert count = ... as first line after opening brace
            # Find the line with the opening { of the resource block body
            while ($i -lt $lines.Count -and $depth -gt 0) {
                $line2 = $lines[$i]
                $output.Add($line2)
                $o2 = ($line2.ToCharArray() | Where-Object { $_ -eq '{' }).Count
                $c2 = ($line2.ToCharArray() | Where-Object { $_ -eq '}' }).Count
                $depth += $o2 - $c2
                $i++
                if ($depth -eq 0) { $inBlock = $false }
            }
            continue
        }
        
        $output.Add($line)
        $i++
    }
    
    # Simpler approach: regex-replace each resource block header to inject count
    # Actually just prepend count to each resource block
    $content = Get-Content $MonitoringFile -Raw
    
    # Add count = var.enable_monitoring ? 1 : 0 to each resource block
    # Pattern: resource "type" "name" { -> resource "type" "name" {\n  count = ...
    $newContent = $content -replace '(resource\s+"[^"]+"\s+"[^"]+"\s*\{)', "`$1`n  count = var.enable_monitoring ? 1 : 0"
    
    # Fix .id references: azurerm_log_analytics_workspace.main.id -> azurerm_log_analytics_workspace.main[0].id
    $newContent = $newContent -replace 'azurerm_log_analytics_workspace\.main\.id', 'azurerm_log_analytics_workspace.main[0].id'
    $newContent = $newContent -replace 'azurerm_application_insights\.main\.id', 'azurerm_application_insights.main[0].id'
    
    if (-not $DryRun) {
        Set-Content -Path $MonitoringFile -Value $newContent -NoNewline
    }
    Write-Host "    [+] Wrapped resources in $MonitoringFile"
}

function New-MinimalMonitoringTf {
    param(
        [string]$Pattern,
        [string]$PatternDir,
        [string]$ResourceLabel  # e.g. "storage_account", "key_vault" etc
    )
    
    $slug = Split-Path $PatternDir -Leaf
    $monFile = Join-Path $PatternDir "monitoring.tf"
    
    $content = @"
# ---------------------------------------------------------------------------
# Optional CAF monitoring — gated by var.enable_monitoring
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "log-${slug}-\${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.tags
}

resource "azurerm_user_assigned_identity" "monitoring" {
  count = var.enable_monitoring ? 1 : 0

  name                = "id-mon-${slug}-\${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                       = "diag-${slug}-\${var.environment}"
  target_resource_id         = azurerm_resource_group.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
"@
    
    if (-not $DryRun) {
        Set-Content -Path $monFile -Value $content -NoNewline
    }
    Write-Host "    [+] Created monitoring.tf in $PatternDir"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
foreach ($pattern in $Patterns) {
    Write-Host "`n>>> $pattern" -ForegroundColor Cyan
    
    $dir     = $pattern -replace '/', '\'
    $monFile = "$dir\monitoring.tf"
    $varFile = "$dir\variables.tf"
    
    if (-not (Test-Path $varFile)) {
        Write-Host "    [SKIP] No variables.tf found" -ForegroundColor Yellow
        continue
    }
    
    if (Test-Path $monFile) {
        Wrap-MonitoringTf -MonitoringFile $monFile
    } else {
        $slug = Split-Path $dir -Leaf
        New-MinimalMonitoringTf -Pattern $pattern -PatternDir $dir -ResourceLabel $slug
    }
    
    Add-EnableMonitoringVariable -VarFile $varFile
    Add-LogRetentionVariable     -VarFile $varFile
}
