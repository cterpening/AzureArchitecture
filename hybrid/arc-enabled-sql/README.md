# Azure Arc-Enabled SQL Server — Hybrid Data Pattern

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
cd hybrid/arc-enabled-sql
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep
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

Terraform provisions Azure-side assessment infrastructure. Register the SQL Server and Arc-enabled machine separately before configuring server-specific telemetry. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)
