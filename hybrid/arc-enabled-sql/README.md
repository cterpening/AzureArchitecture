# Azure Arc-Enabled SQL Server — Hybrid Data Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Overview
Azure Arc-enabled SQL Server extends Azure management capabilities to on-premises and multi-cloud SQL Server instances. This pattern deploys the Azure-side control plane: Log Analytics for SQL assessment, Key Vault for secrets, storage for assessment export, and policy assignment for SQL best practices.

## Architecture

```
On-Premises / Multi-Cloud                Azure (Control Plane)
┌──────────────────────┐                ┌────────────────────────────────────────┐
│  SQL Server 2019+    │                │  Resource Group: rg-arc-sql-<env>      │
│  Arc Agent Installed │────────────────▶                                        │
│  Connected Machine   │  HTTPS (443)   │  ┌──────────────────────────────────┐  │
│  Resource Projection │                │  │  Log Analytics Workspace         │  │
└──────────────────────┘                │  │  SQL Assessment Results           │  │
                                        │  │  Defender for SQL                 │  │
                                        │  └──────────────────────────────────┘  │
                                        │                                        │
                                        │  ┌──────────────────────────────────┐  │
                                        │  │  Storage Account                 │  │
                                        │  │  sql-assessment-results (private)│  │
                                        │  └──────────────────────────────────┘  │
                                        │                                        │
                                        │  ┌──────────────────────────────────┐  │
                                        │  │  Key Vault (RBAC)                │  │
                                        │  │  Arc agent certificates/secrets  │  │
                                        │  └──────────────────────────────────┘  │
                                        └────────────────────────────────────────┘
```

## Components

| Resource | Purpose |
|---|---|
| Resource Group | Control plane resource container |
| Log Analytics Workspace | SQL assessment data, Defender logs |
| Storage Account | SQL assessment result export (private blob) |
| Key Vault (RBAC) | Arc agent certificates and secrets |
| Policy Assignment | SQL Server best practices assessment |

## CAF Naming
- Resource Group: `rg-arc-sql-<env>`
- Log Analytics: `law-arc-sql-<env>`
- Key Vault: `kv-arc-sql-<env>`
- Storage: `starc-sql<env>assess`

## Deployment

### Terraform
```bash
cd hybrid/arc-enabled-sql/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep

Run this example from the starter folder containing this README.
```bash
az deployment group create \
  --resource-group rg-arc-sql-prod \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Onboard SQL Server
```bash
# On the SQL Server host machine
Invoke-WebRequest -Uri https://aka.ms/AzureArcData -OutFile .\AzureArcData.ps1
.\AzureArcData.ps1 `
  --subscriptionId <sub-id> `
  --resourceGroup rg-arc-sql-prod `
  --location eastus2 `
  --workspaceId <law-workspace-id>
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | arc-sql |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-HYBRID-002 |
| DataClassification | Confidential |

## Terraform diagnostics

With monitoring enabled, Terraform exports `AuditEvent` from the starter's assessment Key Vault to its workspace. The existing 90-day default retention is configurable through `log_retention_days`. Register the SQL Server and Arc-enabled machine separately for server-specific telemetry. Review plans from earlier revisions for removal of the old `azurerm_monitor_diagnostic_setting.main[0]` and creation of the vault setting. [Key Vault log categories](https://learn.microsoft.com/azure/azure-monitor/reference/supported-logs/microsoft-keyvault-vaults-logs)

## AVM compatibility

**Bicep.** The original Bicep entry point does not deploy Microsoft.AzureArcData/sqlServerInstances, Microsoft.AzureArcData/sqlManagedInstances.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.AzureArcData/sqlServerInstances, Microsoft.AzureArcData/sqlManagedInstances.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.06 | $168.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
