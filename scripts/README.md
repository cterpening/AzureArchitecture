# Repository utilities

See the [repository audit](../catalog/repository-audit.md#repeat-the-checks) for the full Terraform, Bicep, application and catalog commands.

## Validate a starter

Use PowerShell 7 or Bash with Python 3, Terraform, and either the Bicep CLI or Azure CLI. From the repo root, run `pwsh -File scripts/validate-pattern.ps1 web/app-service-landing-zone` or `bash scripts/validate-pattern.sh web/app-service-landing-zone`. The validator checks formatting, initializes Terraform with its backend disabled, validates the root module, and compiles Bicep. Provider data and compiler outputs go to a temporary directory. Pass `-FixFmt` (PowerShell) or `--fix-fmt` (Bash) to apply Terraform formatting.

The corresponding `validate-all.ps1` and `validate-all.sh` commands discover tracked starter entry points across categories, including single-language starters and nested custom folders. See the [starter checklist](../STARTER_VALIDATION.md) for the mock-plan and Bicep behavioral tests.

For the five AKS starters that grant their generated kubelet identity registry access, run `python scripts/audit-terraform.py --root compute/aks-baseline --output audit.json` with Terraform 1.13.5 and python-hcl2 7.x. Substitute the other starter paths as needed. The audit validates the original configuration first. In its disposable mock checkout it supplies the missing kubelet output, keeps the dependency on the cluster, and checks the principal, AcrPull role and registry scope with monitoring on and off. Verifying an actual image pull requires the deployed cluster.

## Maintain starter monitoring

Use `./scripts/caf-scan.ps1 -FailOnGap` to check the current Terraform starters. Choose a diagnostic target and categories for the deployed service, then run the starter's validation and mock plans. The [scope guide](diagnostic-setting-scopes.md) documents verified targets, resource-level exceptions and migration effects.

The [archived migration sources](archive/monitoring-migrations/) record the September and October 2026 bulk edits. The monitoring generators applied fixed target mappings and generic categories. The locals migration rewrote Terraform input references across starter directories. Current starters have individual monitoring contracts.

## Clean downloaded Terraform packages

From PowerShell 7, preview package removal with `./scripts/cleanup-terraform.ps1 -Path <directory> -WhatIf`. From Bash use `bash scripts/cleanup-terraform.sh <directory> --dry-run`. Omit the preview flag to remove downloaded providers and modules under each `.terraform` directory. Terraform state, dependency locks and backend/workspace metadata are preserved. Run `terraform init` when the packages are needed again.

## IBM Bob Diagnostic Script

**File**: `check-bob-logs.ps1`

**Purpose**: Diagnose IBM Bob freezing or performance issues by checking VS Code and extension logs.

**Usage**:
```powershell
.\scripts\check-bob-logs.ps1
```

**What It Checks:**
- VS Code log locations and recent sessions
- Extension host logs
- Renderer logs
- Main process logs
- Recent errors in logs
- IBM Bob extension installation
- System memory and CPU usage
- VS Code process information
- Recent crash dumps

**Output Example:**
```
IBM Bob Diagnostics
===================

VS Code Logs Location:
  C:\Users\...\AppData\Roaming\Code\logs

Most Recent Log Session:
  C:\Users\...\Code\logs\20260428T201641
  Last Modified: 04/28/2026 20:16:41

System Information:
  OS: Microsoft Windows NT 10.0.26200.0
  Memory: 31.71 GB Total
  Free Memory: 15.87 GB

VS Code Processes:
  PID: 12345 - Memory: 450.23 MB - CPU Time: 00:15:30
```

**When to Use:**
- IBM Bob freezes or becomes unresponsive
- Slow performance or high CPU usage
- After VS Code crashes
- Before reporting issues

**Common Issues Found:**
- High memory usage (>2GB per process)
- Timeout errors in logs
- Extension conflicts
- Network connectivity issues
- API rate limiting

**Next Steps After Running:**
1. Review the log files in the displayed location
2. Look for ERROR or timeout messages
3. Check memory usage of VS Code processes
4. Restart VS Code if memory is high
5. Report issues with log excerpts if needed
