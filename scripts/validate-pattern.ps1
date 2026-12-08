# Use the same non-destructive checks as the Bash entry point.
[CmdletBinding()]
param([Parameter(Position=0)][string]$PatternDir = '.', [switch]$FixFmt)
$options = @($PatternDir)
if ($FixFmt) { $options += '--fix-fmt' }
$python = Get-Command python3 -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $python) { $python = Get-Command python -CommandType Application -ErrorAction Stop }
& $python.Source (Join-Path $PSScriptRoot 'validate_pattern.py') @options
exit $LASTEXITCODE
