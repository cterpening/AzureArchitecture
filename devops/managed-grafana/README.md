# Pattern #103 — Azure Managed Grafana

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

## Overview

Deploys an **Azure Managed Grafana** workspace (Standard SKU) with system-assigned managed identity, integrated monitoring permissions, and a Log Analytics workspace for backend data sourcing.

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

Native Terraform pins AzureRM 5.16.0 and defaults to Grafana 12. Set `grafana_major_version = "13"` for a workspace already on 13. The Bicep and AVM Terraform variants specify Grafana 10. Set `ARM_SUBSCRIPTION_ID` before running a state-backed plan. Review the workspace and role assignments for replacement, and test exported dashboards, data sources, plugins and alert rules on the target major before upgrading. [AzureRM Grafana schema](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/r/dashboard_grafana.html.markdown) · [Dashboard export and import](https://learn.microsoft.com/en-us/azure/managed-grafana/how-to-migrate)

```hcl
module "grafana" {
  source       = "./devops/managed-grafana/terraform"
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

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-dashboard-grafana 0.1.0](https://registry.terraform.io/modules/Azure/avm-res-dashboard-grafana/azurerm/0.1.0). The AVM index marks this published release Orphaned. After initialization, run `python scripts/avm_terraform_plans.py devops/managed-grafana/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Dashboard/grafana.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $3.08 | $93.80 | $1,125.59 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
