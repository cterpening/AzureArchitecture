# Enabling Verbose Logging for IBM Bob and VS Code

This guide explains how to enable detailed logging to troubleshoot IBM Bob freezing or performance issues.

## VS Code Logging Levels

### Method 1: Command Line Arguments (Recommended for Troubleshooting)

Start VS Code with verbose logging:

**Windows (PowerShell):**
```powershell
# Maximum verbosity
code --log trace --verbose

# Or specify log level
code --log debug

# With specific extension logging
code --log trace --log-extension-host-communication
```

**Windows (Command Prompt):**
```cmd
code --log trace --verbose
```

**Linux/macOS:**
```bash
code --log trace --verbose
```

### Method 2: VS Code Settings

Add to your `settings.json` (File → Preferences → Settings → Open Settings JSON):

```json
{
  // Enable verbose logging
  "log.level": "trace",
  
  // Enable extension host logging
  "extensions.logLevel": "trace",
  
  // Enable developer tools on startup
  "window.openDevToolsOnStartup": true,
  
  // Log all extension host communication
  "extensions.experimental.affinity": {
    "*": 1
  }
}
```

### Method 3: Developer Tools Console

1. Open VS Code
2. Press `Ctrl+Shift+I` (Windows/Linux) or `Cmd+Option+I` (macOS)
3. Go to Console tab
4. Set filter to "Verbose" or "All levels"
5. Look for messages related to extensions or IBM Bob

## IBM Bob Specific Logging

### Enable IBM Bob Debug Mode

If IBM Bob has configuration settings:

1. Open Command Palette (`Ctrl+Shift+P` / `Cmd+Shift+P`)
2. Type "Preferences: Open User Settings (JSON)"
3. Add IBM Bob specific settings:

```json
{
  // IBM Bob logging (if supported)
  "ibm.bob.logging.level": "debug",
  "ibm.bob.logging.verbose": true,
  "ibm.bob.diagnostics.enabled": true,
  
  // Alternative naming conventions
  "bob.log.level": "trace",
  "bob.debug": true
}
```

### Check Extension Output

1. View → Output (`Ctrl+Shift+U` / `Cmd+Shift+U`)
2. Select "IBM Bob" or "Bob" from dropdown
3. This shows real-time extension logs

## Log Levels Explained

| Level | Description | Use Case |
|-------|-------------|----------|
| `error` | Only errors | Production (default) |
| `warn` | Errors and warnings | Normal use |
| `info` | Informational messages | General troubleshooting |
| `debug` | Detailed debug info | Active debugging |
| `trace` | Everything including API calls | Deep troubleshooting |

## Collecting Logs for Troubleshooting

### 1. Start with Verbose Logging

```powershell
# Close all VS Code instances first
Get-Process Code -ErrorAction SilentlyContinue | Stop-Process -Force

# Start with verbose logging
code --log trace --verbose --wait
```

### 2. Reproduce the Issue

- Perform the actions that cause freezing
- Note the exact time when freezing occurs
- Wait at least 30 seconds after freeze

### 3. Collect Logs

Run the diagnostic script:
```powershell
.\scripts\check-bob-logs.ps1
```

Then manually check these locations:

**Windows:**
```
%APPDATA%\Code\logs\<timestamp>\
  - exthost\output_logging_<timestamp>\
  - renderer1.log
  - main.log
```

**Linux:**
```
~/.config/Code/logs/<timestamp>/
```

**macOS:**
```
~/Library/Application Support/Code/logs/<timestamp>/
```

### 4. Search for Specific Patterns

```powershell
# Search for errors in recent logs
$logPath = "$env:APPDATA\Code\logs"
$recentLog = Get-ChildItem $logPath -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 1

# Search for timeout errors
Select-String -Path "$($recentLog.FullName)\*.log" -Pattern "timeout|freeze|hang|unresponsive" -CaseSensitive:$false

# Search for IBM Bob specific errors
Select-String -Path "$($recentLog.FullName)\*.log" -Pattern "bob|ibm" -CaseSensitive:$false

# Search for memory issues
Select-String -Path "$($recentLog.FullName)\*.log" -Pattern "memory|heap|out of memory" -CaseSensitive:$false
```

## Performance Profiling

### Enable CPU Profiling

1. Open Command Palette
2. Type "Developer: Startup Performance"
3. This shows extension load times and performance metrics

### Enable Extension Profiling

1. Open Command Palette
2. Type "Developer: Show Running Extensions"
3. Click "Record" to profile extension performance
4. Reproduce the issue
5. Stop recording and analyze

### Memory Profiling

1. Open Developer Tools (`Ctrl+Shift+I`)
2. Go to Memory tab
3. Take heap snapshot before issue
4. Reproduce issue
5. Take another heap snapshot
6. Compare to find memory leaks

## Network Logging

If IBM Bob makes API calls:

### Enable Network Logging

1. Open Developer Tools (`Ctrl+Shift+I`)
2. Go to Network tab
3. Enable "Preserve log"
4. Filter by "XHR" or "Fetch" to see API calls
5. Look for:
   - Failed requests (red)
   - Slow requests (>5s)
   - Timeout errors

### Check Network Issues

```powershell
# Test connectivity to IBM services
Test-NetConnection api.ibm.com -Port 443
Test-NetConnection cloud.ibm.com -Port 443

# Check DNS resolution
Resolve-DnsName api.ibm.com
```

## Advanced Debugging

### Launch VS Code in Debug Mode

Create a launch configuration:

1. Create `.vscode/launch.json` in your workspace:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Launch VS Code with Logging",
      "type": "extensionHost",
      "request": "launch",
      "args": [
        "--extensionDevelopmentPath=${workspaceFolder}",
        "--log=trace"
      ],
      "outFiles": [
        "${workspaceFolder}/out/**/*.js"
      ]
    }
  ]
}
```

### Enable Extension Host Debugging

1. Open Command Palette
2. Type "Developer: Toggle Developer Tools"
3. In Console, type:
   ```javascript
   // Enable verbose logging
   console.log('Extension Host Debug Mode');
   
   // Monitor extension activation
   vscode.extensions.all.forEach(ext => {
     console.log(`Extension: ${ext.id}, Active: ${ext.isActive}`);
   });
   ```

## Automated Log Collection Script

Save this as `collect-logs.ps1`:

```powershell
# Collect all relevant logs for troubleshooting
$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$outputDir = ".\logs-$timestamp"
New-Item -ItemType Directory -Path $outputDir -Force

# Copy VS Code logs
$vsCodeLogs = "$env:APPDATA\Code\logs"
$recentLog = Get-ChildItem $vsCodeLogs -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 1
Copy-Item -Path $recentLog.FullName -Destination "$outputDir\vscode-logs" -Recurse

# Run diagnostics
.\scripts\check-bob-logs.ps1 > "$outputDir\diagnostics.txt"

# Collect system info
Get-ComputerInfo | Out-File "$outputDir\system-info.txt"
Get-Process Code -ErrorAction SilentlyContinue | Format-List * | Out-File "$outputDir\vscode-processes.txt"

# Create summary
@"
Log Collection Summary
=====================
Timestamp: $timestamp
VS Code Logs: $outputDir\vscode-logs
Diagnostics: $outputDir\diagnostics.txt
System Info: $outputDir\system-info.txt

Next Steps:
1. Review the logs in $outputDir
2. Look for ERROR, timeout, or freeze messages
3. Check memory usage in vscode-processes.txt
4. Share relevant log excerpts when reporting issues
"@ | Out-File "$outputDir\README.txt"

Write-Host "Logs collected in: $outputDir" -ForegroundColor Green
explorer $outputDir
```

## Common Log Patterns to Look For

### Freezing Issues
```
[error] Extension host terminated unexpectedly
[error] Timeout waiting for extension
[warn] Extension activation took longer than expected
```

### Memory Issues
```
[error] Out of memory
[warn] Heap size exceeded
[error] Cannot allocate memory
```

### Network Issues
```
[error] Request timeout
[error] ECONNREFUSED
[error] Network error
[warn] Slow network response
```

### Extension Conflicts
```
[error] Extension conflict detected
[warn] Multiple extensions providing same feature
[error] Extension failed to activate
```

## Disabling Logging

After troubleshooting, disable verbose logging:

1. Remove `--log trace` from launch arguments
2. Reset settings.json:
   ```json
   {
     "log.level": "info"
   }
   ```
3. Restart VS Code normally

## Getting Help

When reporting issues, include:

1. **Log excerpts** showing the error
2. **Timestamp** when issue occurred
3. **Steps to reproduce**
4. **System information** from diagnostic script
5. **Extension list** and versions
6. **Network conditions** if relevant

Run this to get a summary:
```powershell
.\scripts\check-bob-logs.ps1
Get-Process Code -ErrorAction SilentlyContinue | Format-Table Id, WorkingSet64, CPU