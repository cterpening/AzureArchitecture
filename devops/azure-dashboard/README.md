# Azure Dashboard

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #221 — Azure Portal Dashboard for centralized operational visibility.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_portal_dashboard` | Shared operations dashboard with an empty lens and a 24-hour time range |
| `azurerm_log_analytics_workspace` and `azurerm_user_assigned_identity` | Optional monitoring resources |

## Usage

The native starter requires Terraform 1.11.0 or later and AzureRM 5.16.0. For a live plan, set `ARM_SUBSCRIPTION_ID` to the dashboard subscription. Run the following from the starter directory for a new deployment.

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

### Adopt an existing dashboard

If `terraform state list` shows `azurerm_dashboard.main`, adopt the dashboard at its new Terraform address before upgrading the provider. Both addresses represent the same `Microsoft.Portal/dashboards` resource. [AzureRM 3.x deprecation](https://registry.terraform.io/providers/hashicorp/azurerm/3.117.1/docs/resources/dashboard) · [AzureRM 5.x import](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/portal_dashboard#import)

1. In the existing backend and workspace, back up state and the lock file. Read the old resource's full ARM ID with `terraform state show azurerm_dashboard.main`. Save the dashboard JSON if the portal layout has been customized.
2. Use this starter's new resource declaration with AzureRM **3.117.1** temporarily. That version understands both resource types. In the same root, create the following temporary file, using the exact ID from step 1.

   ```hcl
   removed {
     from = azurerm_dashboard.main
     lifecycle {
       destroy = false
     }
   }

   import {
     to = azurerm_portal_dashboard.main
     id = "/subscriptions/<subscription>/resourceGroups/<group>/providers/Microsoft.Portal/dashboards/<dashboard>"
   }
   ```

3. Run `terraform init -upgrade` and save a plan. Check for one import, removal of the old state binding, and zero dashboard creates, updates or destroys. If the layout differs, copy the deployed properties into `dashboard_properties` and plan again. Apply the reviewed plan and confirm `dashboard_id` still matches the original ARM ID.
4. Remove the temporary blocks, restore the 5.16.0 pin and run `terraform init -upgrade` again. Review a refreshed plan with the same workspace and inputs.

## Terraform diagnostics

The Portal dashboard uses Microsoft.Portal/dashboards. Azure Monitor lists dashboard resource logs under Microsoft.Dashboard/dashboards, a different resource type. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-portal-dashboard 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-portal-dashboard/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/azure-dashboard/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/portal/dashboard 0.3.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/portal/dashboard/0.3.2/avm/res/portal/dashboard).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
