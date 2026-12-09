# Azure Dashboard

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #221 — Azure Portal Dashboard for centralized operational visibility.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_dashboard` | Portal dashboard tile |
| `azurerm_log_analytics_workspace` | Backend log source |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform diagnostics

The Portal dashboard uses Microsoft.Portal/dashboards. Azure Monitor lists dashboard resource logs under Microsoft.Dashboard/dashboards, a different resource type. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-portal-dashboard 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-portal-dashboard/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/azure-dashboard/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/portal/dashboard 0.3.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/portal/dashboard/0.3.2/avm/res/portal/dashboard).
