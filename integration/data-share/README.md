# Pattern #96 — Azure Data Share

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Overview

Deploys an **Azure Data Share** solution enabling governed, scheduled data sharing with external or internal consumers. Includes a backing Storage Account with a private container, daily snapshot scheduling, and a role assignment so the Data Share managed identity can read blobs.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Logical container |
| Log Analytics Workspace | `log-<project>-<suffix>` | Centralised monitoring |
| Storage Account | `st<project><suffix>` | Data source storage |
| Storage Container | `shared-data` | Container holding shared datasets |
| Data Share Account | `dsa-<project>-<suffix>` | Data Share management plane |
| Data Share | `<project>-share` | CopyBased share with daily snapshot |
| Role Assignment | Storage Blob Data Reader | Grants MSI read access to storage |
| Diagnostic Setting | `diag-dsa-<suffix>` | Log/metric forwarding |

## Prerequisites

- Azure subscription with Contributor access
- Resource providers `Microsoft.DataShare` and `Microsoft.Storage` registered
- Terraform >= 1.3 or Azure CLI / Bicep toolchain

## Usage — Terraform

```hcl
module "data_share" {
  source       = "./integration/data-share/terraform"
  project_name = "myapp"
  environment  = "prod"
  location     = "eastus"
  owner        = "data-team"
  cost_center  = "CC-5678"
}
```

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=myapp" -var="owner=data-team" -var="cost_center=CC-5678"
terraform -chdir=terraform apply
```

## Usage — Bicep

```bash
az group create --name rg-myapp-prod --location eastus
az deployment group create \
  --resource-group rg-myapp-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp owner=data-team costCenter=CC-5678
```

## Variables

| Name | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name (max 14, lowercase alphanumeric) |
| `environment` | string | `dev` | Environment (dev/staging/prod) |
| `location` | string | `eastus` | Azure region |
| `log_retention_days` | number | `30` | Log Analytics retention (days) |
| `owner` | string | — | Owner tag value |
| `cost_center` | string | — | Cost centre tag value |
| `tags` | map(string) | `{}` | Additional tags |

## Outputs

| Name | Description |
|---|---|
| `resource_group_name` | Resource group name |
| `data_share_account_name` | Data Share account name |
| `data_share_name` | Data Share name |
| `storage_account_name` | Storage account name |
| `log_analytics_workspace_id` | Log Analytics workspace resource ID |

## Notes on Snapshot Schedule

The `start_time` for the daily snapshot is set to today's date at `06:00 UTC`. For production workloads, pin this to a known future date rather than relying on `timestamp()`, which is re-evaluated on every `terraform -chdir=terraform apply`.

## Security Notes

- TLS 1.2 enforced on storage account
- Public blob access is disabled
- Data Share account uses system-assigned identity for least-privilege blob reading

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.DataShare/accounts.

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.DataShare/accounts. A storage account module covers the data source only.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.51 | $15.55 | $186.66 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
