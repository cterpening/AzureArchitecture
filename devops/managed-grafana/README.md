# Pattern #103 — Azure Managed Grafana

## Overview

Deploys an **Azure Managed Grafana** workspace (Standard SKU, Grafana v10) with system-assigned managed identity, integrated monitoring permissions, and a Log Analytics workspace for backend data sourcing.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Container for all resources |
| Log Analytics Workspace | `law-<project>-<suffix>` | Central log store |
| Azure Managed Grafana | `amg-<project>-<suffix>` | Grafana dashboard service |
| Role Assignment | Monitoring Reader (subscription) | Allows Grafana MSI to read metrics |
| Role Assignment | Grafana Admin (Grafana resource) | Grants deployer full Grafana access |

## Prerequisites

- Azure subscription with `Microsoft.Dashboard` resource provider registered
- The deploying identity must have **Owner** or **User Access Administrator** on the subscription (for role assignments)

## Usage

### Terraform

```hcl
module "grafana" {
  source       = "./devops/managed-grafana"
  project_name = "myproject"
  environment  = "dev"
  owner        = "platform-team"
  cost_center  = "CC-1001"
}
```

### Bicep

```bash
az deployment group create \
  --resource-group rg-myproject \
  --template-file bicep/main.bicep \
  --parameters projectName=myproject environment=dev \
               owner=platform-team costCenter=CC-1001 \
               deployingPrincipalId=$(az ad signed-in-user show --query id -o tsv)
```

## Inputs

| Variable | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name, max 14 chars |
| `environment` | string | — | Environment label |
| `location` | string | `eastus` | Azure region |
| `log_retention_days` | number | `30` | Log retention in days |
| `owner` | string | — | Owner tag |
| `cost_center` | string | — | Cost center tag |

## Outputs

| Output | Description |
|---|---|
| `grafana_endpoint` | HTTPS URL of the Grafana workspace |
| `grafana_id` | Azure resource ID |
| `log_analytics_workspace_id` | Workspace resource ID |
