<#
.SYNOPSIS
    Checks IBM Bob and VS Code logs for troubleshooting freezing issues.

.DESCRIPTION
    This script helps locate and display recent logs from IBM Bob extension
    and VS Code to diagnose freezing or performance issues.

.EXAMPLE
    .\check-bob-logs.ps1
#>

$ErrorActionPreference = "Continue"

Write-Host "IBM Bob Diagnostics" -ForegroundColor Cyan
Write-Host "===================" -ForegroundColor Cyan
Write-Host ""

# VS Code logs location
$vsCodeLogsPath = "$env:APPDATA\Code\logs"
if (Test-Path $vsCodeLogsPath) {
    Write-Host "VS Code Logs Location:" -ForegroundColor Yellow
    Write-Host "  $vsCodeLogsPath" -ForegroundColor Gray
    Write-Host ""
    
    # Find most recent log folder
    $recentLog = Get-ChildItem -Path $vsCodeLogsPath -Directory | 
                 Sort-Object LastWriteTime -Descending | 
                 Select-Object -First 1
    
    if ($recentLog) {
        Write-Host "Most Recent Log Session:" -ForegroundColor Yellow
        Write-Host "  $($recentLog.FullName)" -ForegroundColor Gray
        Write-Host "  Last Modified: $($recentLog.LastWriteTime)" -ForegroundColor Gray
        Write-Host ""
        
        # Check for extension host logs
        $extHostPath = Join-Path $recentLog.FullName "exthost"
        if (Test-Path $extHostPath) {
            Write-Host "Extension Host Logs:" -ForegroundColor Yellow
            Get-ChildItem -Path $extHostPath -File | 
                Sort-Object LastWriteTime -Descending | 
                Select-Object -First 5 | 
                ForEach-Object {
                    Write-Host "  $($_.Name) - $($_.LastWriteTime) - $([math]::Round($_.Length/1KB, 2)) KB" -ForegroundColor Gray
                }
            Write-Host ""
        }
        
        # Check for renderer logs
        $rendererLogs = Get-ChildItem -Path $recentLog.FullName -Filter "renderer*.log" -File
        if ($rendererLogs) {
            Write-Host "Renderer Logs:" -ForegroundColor Yellow
            $rendererLogs | 
                Sort-Object LastWriteTime -Descending | 
                Select-Object -First 3 | 
                ForEach-Object {
                    Write-Host "  $($_.Name) - $($_.LastWriteTime) - $([math]::Round($_.Length/1KB, 2)) KB" -ForegroundColor Gray
                }
            Write-Host ""
        }
        
        # Check for main process log
        $mainLog = Join-Path $recentLog.FullName "main.log"
        if (Test-Path $mainLog) {
            Write-Host "Main Process Log:" -ForegroundColor Yellow
            Write-Host "  $mainLog" -ForegroundColor Gray
            $mainLogInfo = Get-Item $mainLog
            Write-Host "  Size: $([math]::Round($mainLogInfo.Length/1KB, 2)) KB" -ForegroundColor Gray
            Write-Host ""
            
            # Check for recent errors
            Write-Host "Recent Errors in Main Log (last 10):" -ForegroundColor Yellow
            $errors = Select-String -Path $mainLog -Pattern "\[error\]|\[ERR\]|ERROR" -CaseSensitive:$false | 
                     Select-Object -Last 10
            if ($errors) {
                $errors | ForEach-Object {
                    Write-Host "  Line $($_.LineNumber): $($_.Line.Substring(0, [Math]::Min(100, $_.Line.Length)))" -ForegroundColor Red
                }
            } else {
                Write-Host "  No recent errors found" -ForegroundColor Green
            }
            Write-Host ""
        }
    }
} else {
    Write-Host "VS Code logs not found at: $vsCodeLogsPath" -ForegroundColor Red
    Write-Host ""
}

# Check VS Code extensions folder
$extensionsPath = "$env:USERPROFILE\.vscode\extensions"
if (Test-Path $extensionsPath) {
    Write-Host "VS Code Extensions:" -ForegroundColor Yellow
    $bobExtensions = Get-ChildItem -Path $extensionsPath -Directory | 
                     Where-Object { $_.Name -like "*ibm*" -or $_.Name -like "*bob*" }
    
    if ($bobExtensions) {
        $bobExtensions | ForEach-Object {
            Write-Host "  $($_.Name)" -ForegroundColor Gray
            Write-Host "    Last Modified: $($_.LastWriteTime)" -ForegroundColor Gray
        }
    } else {
        Write-Host "  No IBM Bob extensions found" -ForegroundColor Gray
    }
    Write-Host ""
}

# Check for crash dumps
$crashDumpsPath = "$env:APPDATA\Code\CrashDumps"
if (Test-Path $crashDumpsPath) {
    $recentCrashes = Get-ChildItem -Path $crashDumpsPath -File | 
                     Where-Object { $_.LastWriteTime -gt (Get-Date).AddDays(-7) } |
                     Sort-Object LastWriteTime -Descending
    
    if ($recentCrashes) {
        Write-Host "Recent Crash Dumps (last 7 days):" -ForegroundColor Red
        $recentCrashes | Select-Object -First 5 | ForEach-Object {
            Write-Host "  $($_.Name) - $($_.LastWriteTime)" -ForegroundColor Red
        }
        Write-Host ""
    }
}

# System information
Write-Host "System Information:" -ForegroundColor Yellow
Write-Host "  OS: $([System.Environment]::OSVersion.VersionString)" -ForegroundColor Gray
Write-Host "  PowerShell: $($PSVersionTable.PSVersion)" -ForegroundColor Gray
Write-Host "  Memory: $([math]::Round((Get-CimInstance Win32_OperatingSystem).TotalVisibleMemorySize/1MB, 2)) GB Total" -ForegroundColor Gray
Write-Host "  Free Memory: $([math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB, 2)) GB" -ForegroundColor Gray
Write-Host ""

# VS Code processes
Write-Host "VS Code Processes:" -ForegroundColor Yellow
$codeProcesses = Get-Process -Name "Code" -ErrorAction SilentlyContinue
if ($codeProcesses) {
    $codeProcesses | ForEach-Object {
        $memoryMB = [math]::Round($_.WorkingSet64/1MB, 2)
        $cpuTime = $_.TotalProcessorTime.ToString("hh\:mm\:ss")
        Write-Host "  PID: $($_.Id) - Memory: $memoryMB MB - CPU Time: $cpuTime" -ForegroundColor Gray
    }
} else {
    Write-Host "  No VS Code processes running" -ForegroundColor Gray
}
Write-Host ""

Write-Host "===================" -ForegroundColor Cyan
Write-Host "Diagnostic Tips:" -ForegroundColor Cyan
Write-Host "1. Check the most recent log files for errors" -ForegroundColor Gray
Write-Host "2. Look for 'timeout', 'freeze', or 'hang' messages" -ForegroundColor Gray
Write-Host "3. Check memory usage - high memory can cause freezing" -ForegroundColor Gray
Write-Host "4. Review crash dumps if any exist" -ForegroundColor Gray
Write-Host "5. Try: Ctrl+Shift+P → 'Developer: Open Logs Folder'" -ForegroundColor Gray
Write-Host ""
Write-Host "To open logs folder in Explorer:" -ForegroundColor Yellow
Write-Host "  explorer `"$vsCodeLogsPath`"" -ForegroundColor Cyan
Write-Host ""

# Made with Bob
