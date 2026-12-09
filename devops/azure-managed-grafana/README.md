# Azure Managed Grafana

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

Pattern #225 — Azure Managed Grafana (Standard SKU) with Azure Monitor Workspace integration.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_dashboard_grafana` | Managed Grafana (Standard, API key enabled) |
| `azurerm_monitor_workspace` | Azure Monitor Prometheus workspace |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-dashboard-grafana 0.1.0](https://registry.terraform.io/modules/Azure/avm-res-dashboard-grafana/azurerm/0.1.0). The AVM index marks this published release Orphaned. After initialization, run `python scripts/avm_terraform_plans.py devops/azure-managed-grafana/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Dashboard/grafana, Microsoft.Monitor/accounts.
