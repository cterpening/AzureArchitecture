<#
.SYNOPSIS
    Recursively cleans up Terraform temporary files and directories.

.DESCRIPTION
    This script removes Terraform-generated files that should not be in source control:
    - .terraform/ directories
    - .terraform.lock.hcl files
    - terraform.tfstate files
    - terraform.tfstate.backup files
    - .terraform.tfstate.lock.info files
    - crash.log files

.PARAMETER Path
    The root path to start cleaning from. Defaults to current directory.

.PARAMETER WhatIf
    Shows what would be deleted without actually deleting.

.EXAMPLE
    .\cleanup-terraform.ps1
    Cleans the current directory and all subdirectories.

.EXAMPLE
    .\cleanup-terraform.ps1 -Path C:\src\AzureSandbox -WhatIf
    Shows what would be deleted without actually deleting.
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter()]
    [string]$Path = (Get-Location).Path
)

Write-Host "Terraform Cleanup Script" -ForegroundColor Cyan
Write-Host "========================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Scanning path: $Path" -ForegroundColor Yellow
Write-Host ""

$itemsToRemove = @(
    # Directories
    @{
        Name = ".terraform directories"
        Pattern = ".terraform"
        Type = "Directory"
    },
    # Files
    @{
        Name = ".terraform.lock.hcl files"
        Pattern = ".terraform.lock.hcl"
        Type = "File"
    },
    @{
        Name = "terraform.tfstate files"
        Pattern = "terraform.tfstate"
        Type = "File"
    },
    @{
        Name = "terraform.tfstate.backup files"
        Pattern = "terraform.tfstate.backup"
        Type = "File"
    },
    @{
        Name = ".terraform.tfstate.lock.info files"
        Pattern = ".terraform.tfstate.lock.info"
        Type = "File"
    },
    @{
        Name = "crash.log files"
        Pattern = "crash.log"
        Type = "File"
    }
)

$totalRemoved = 0
$totalSize = 0

foreach ($item in $itemsToRemove) {
    Write-Host "Searching for $($item.Name)..." -ForegroundColor Gray
    
    if ($item.Type -eq "Directory") {
        $found = Get-ChildItem -Path $Path -Directory -Recurse -Force -ErrorAction SilentlyContinue | 
                 Where-Object { $_.Name -eq $item.Pattern }
    } else {
        $found = Get-ChildItem -Path $Path -File -Recurse -Force -ErrorAction SilentlyContinue | 
                 Where-Object { $_.Name -eq $item.Pattern }
    }
    
    if ($found) {
        $count = ($found | Measure-Object).Count
        Write-Host "  Found $count item(s)" -ForegroundColor Yellow
        
        foreach ($foundItem in $found) {
            $size = 0
            if ($item.Type -eq "Directory") {
                $size = (Get-ChildItem -Path $foundItem.FullName -Recurse -Force -ErrorAction SilentlyContinue | 
                        Measure-Object -Property Length -Sum -ErrorAction SilentlyContinue).Sum
            } else {
                $size = $foundItem.Length
            }
            
            $sizeKB = [math]::Round($size / 1KB, 2)
            $sizeMB = [math]::Round($size / 1MB, 2)
            $sizeDisplay = if ($sizeMB -gt 1) { "$sizeMB MB" } else { "$sizeKB KB" }
            
            if ($WhatIf) {
                Write-Host "  [WHATIF] Would remove: $($foundItem.FullName) ($sizeDisplay)" -ForegroundColor Magenta
            } else {
                try {
                    Remove-Item -Path $foundItem.FullName -Recurse -Force -ErrorAction Stop
                    Write-Host "  [REMOVED] $($foundItem.FullName) ($sizeDisplay)" -ForegroundColor Green
                    $totalRemoved++
                    $totalSize += $size
                } catch {
                    Write-Host "  [ERROR] Failed to remove: $($foundItem.FullName)" -ForegroundColor Red
                    Write-Host "    Error: $($_.Exception.Message)" -ForegroundColor Red
                }
            }
        }
    } else {
        Write-Host "  No items found" -ForegroundColor Gray
    }
    Write-Host ""
}

Write-Host "========================" -ForegroundColor Cyan
if ($WhatIf) {
    Write-Host "WhatIf Mode: No files were actually deleted" -ForegroundColor Magenta
} else {
    $totalSizeMB = [math]::Round($totalSize / 1MB, 2)
    Write-Host "Cleanup complete!" -ForegroundColor Green
    Write-Host "Total items removed: $totalRemoved" -ForegroundColor Green
    Write-Host "Total space freed: $totalSizeMB MB" -ForegroundColor Green
}
Write-Host ""

# Made with Bob
