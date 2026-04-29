# Utility Scripts

This directory contains utility scripts for managing the Azure Architecture implementations repository.

## Terraform Cleanup Scripts

These scripts recursively remove Terraform temporary files and directories that should not be in source control.

### Files Removed

- `.terraform/` directories
- `.terraform.lock.hcl` files
- `terraform.tfstate` files
- `terraform.tfstate.backup` files
- `.terraform.tfstate.lock.info` files
- `crash.log` files

### PowerShell Script

**File**: `cleanup-terraform.ps1`

**Usage**:
```powershell
# Clean current directory
.\scripts\cleanup-terraform.ps1

# Clean specific path
.\scripts\cleanup-terraform.ps1 -Path C:\src\AzureSandbox

# Dry run (show what would be deleted)
.\scripts\cleanup-terraform.ps1 -WhatIf

# Clean specific path with dry run
.\scripts\cleanup-terraform.ps1 -Path C:\src\AzureSandbox -WhatIf
```

**Features**:
- Color-coded output
- Shows size of items being removed
- Supports `-WhatIf` for dry runs
- Error handling with detailed messages
- Summary statistics

### Bash Script

**File**: `cleanup-terraform.sh`

**Usage**:
```bash
# Make executable (first time only)
chmod +x scripts/cleanup-terraform.sh

# Clean current directory
./scripts/cleanup-terraform.sh

# Clean specific path
./scripts/cleanup-terraform.sh /path/to/project

# Dry run (show what would be deleted)
./scripts/cleanup-terraform.sh --dry-run

# Clean specific path with dry run
./scripts/cleanup-terraform.sh /path/to/project --dry-run
```

**Features**:
- Color-coded output
- Shows size of items being removed
- Supports `--dry-run` for testing
- Cross-platform compatible (Linux/macOS)
- Summary statistics

## Examples

### Before Running Terraform Init

Clean up any previous Terraform state before initializing:

```powershell
# PowerShell
.\scripts\cleanup-terraform.ps1
cd data\real-time-analytics-stream-analytics
terraform init
```

```bash
# Bash
./scripts/cleanup-terraform.sh
cd data/real-time-analytics-stream-analytics
terraform init
```

### After Testing

Clean up after running Terraform commands:

```powershell
# PowerShell - dry run first to see what will be removed
.\scripts\cleanup-terraform.ps1 -WhatIf

# Then actually clean
.\scripts\cleanup-terraform.ps1
```

```bash
# Bash - dry run first
./scripts/cleanup-terraform.sh --dry-run

# Then actually clean
./scripts/cleanup-terraform.sh
```

### Clean Entire Repository

```powershell
# PowerShell
.\scripts\cleanup-terraform.ps1 -Path .
```

```bash
# Bash
./scripts/cleanup-terraform.sh .
```

## Output Example

```
Terraform Cleanup Script
========================

Scanning path: C:\src\AzureSandbox

Searching for .terraform directories...
  [REMOVED] C:\src\AzureSandbox\data\real-time-analytics-stream-analytics\.terraform (15.23 MB)

Searching for .terraform.lock.hcl files...
  [REMOVED] C:\src\AzureSandbox\data\real-time-analytics-stream-analytics\.terraform.lock.hcl (3.45 KB)

Searching for terraform.tfstate files...
  No items found

========================
Cleanup complete!
Total items removed: 2
Total space freed: 15.23 MB
```

## Safety Features

Both scripts include:
- **Dry run mode**: Test before actually deleting
- **Error handling**: Continues even if some files can't be deleted
- **Detailed output**: Shows exactly what is being removed
- **Size reporting**: See how much space is being freed

## Notes

- These scripts are safe to run multiple times
- They only remove Terraform-generated files, not your source code
- The `.gitignore` files in each solution already exclude these files
- Run these scripts before committing to ensure clean commits
- Useful for CI/CD pipelines to ensure clean builds

## Adding to Git Hooks

You can add these scripts to git hooks for automatic cleanup:

### Pre-commit Hook

Create `.git/hooks/pre-commit`:

```bash
#!/bin/bash
echo "Running Terraform cleanup..."
./scripts/cleanup-terraform.sh --dry-run
```

Make it executable:
```bash
chmod +x .git/hooks/pre-commit