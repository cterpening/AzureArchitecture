# Azure Managed Grafana

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

Pattern #225 — Azure Managed Grafana (Standard SKU) with Azure Monitor Workspace integration.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_dashboard_grafana` | Managed Grafana (Standard, API key enabled) |
| `azurerm_monitor_workspace` | Azure Monitor Prometheus workspace |

## Usage

Native Terraform pins AzureRM 5.16.0 and defaults to Grafana 12. Set `grafana_major_version = "13"` for a workspace already on 13. Bicep specifies Grafana 10 and the AVM Terraform variant specifies Grafana 9. For an existing workspace, export its dashboards, check the installed plugins and exercise panels, data sources and alert rules on the target major. Set `ARM_SUBSCRIPTION_ID` and inspect a state-backed plan for workspace replacement before applying. [AzureRM Grafana schema](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/r/dashboard_grafana.html.markdown) · [Dashboard export and import](https://learn.microsoft.com/en-us/azure/managed-grafana/how-to-migrate)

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

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $3.14 | $95.40 | $1,144.79 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
