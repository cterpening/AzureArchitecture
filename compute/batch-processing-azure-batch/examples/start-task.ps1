# Start Task Script for Windows Batch Nodes
# This script runs when a node starts and prepares the environment

$ErrorActionPreference = "Stop"

Write-Host "=========================================="
Write-Host "Batch Node Start Task"
Write-Host "=========================================="
Write-Host "Node: $env:COMPUTERNAME"
Write-Host "Start time: $((Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))"
Write-Host "User: $env:USERNAME"
Write-Host "Working directory: $(Get-Location)"
Write-Host "=========================================="

# Install Chocolatey
Write-Host "Installing Chocolatey..."
Set-ExecutionPolicy Bypass -Scope Process -Force
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
Invoke-Expression ((New-Object System.Net.WebClient).DownloadString('https://chocolatey.org/install.ps1'))

# Refresh environment
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")

# Install Python
Write-Host "Installing Python..."
choco install python -y --no-progress

# Refresh environment again
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")

# Install Python packages
Write-Host "Installing Python packages..."
python -m pip install --quiet --upgrade pip
pip install --quiet numpy pandas requests azure-storage-blob azure-identity

# Create working directories
Write-Host "Creating working directories..."
$directories = @(
    "C:\BatchData\Input",
    "C:\BatchData\Output",
    "C:\BatchData\Logs",
    "C:\BatchData\Temp"
)

foreach ($dir in $directories) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
}

# Download application files (if needed)
# Write-Host "Downloading application files..."
# Invoke-WebRequest -Uri "https://example.com/app.zip" -OutFile "C:\Temp\app.zip"
# Expand-Archive -Path "C:\Temp\app.zip" -DestinationPath "C:\Program Files\BatchApp" -Force

# Set environment variables
Write-Host "Setting environment variables..."
[Environment]::SetEnvironmentVariable("BATCH_NODE_ID", $env:COMPUTERNAME, "Machine")
[Environment]::SetEnvironmentVariable("BATCH_DATA_DIR", "C:\BatchData", "Machine")

# Verify installations
Write-Host "Verifying installations..."
Write-Host "Python version: $(python --version)"
Write-Host "Pip version: $(pip --version)"

# System information
Write-Host "=========================================="
Write-Host "System Information"
Write-Host "=========================================="
Write-Host "OS: $((Get-WmiObject Win32_OperatingSystem).Caption)"
Write-Host "OS Version: $((Get-WmiObject Win32_OperatingSystem).Version)"
Write-Host "CPU: $((Get-WmiObject Win32_Processor).NumberOfCores) cores"
Write-Host "Memory: $([math]::Round((Get-WmiObject Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 2)) GB"
Write-Host "Disk: $([math]::Round((Get-WmiObject Win32_LogicalDisk -Filter "DeviceID='C:'").Size / 1GB, 2)) GB"
Write-Host "=========================================="

Write-Host "Node setup completed successfully"
Write-Host "End time: $((Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))"
Write-Host "=========================================="

exit 0

# Made with Bob
