# Cost estimate for `hybrid/azure-stack-hci/aks-baseline`

**Partial · Log ingestion only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../terraform/tests/baseline.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_role_assignment.operators`](../../terraform/main.tf)
- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.cluster`](../../terraform/main.tf), [`azapi_resource.provisioned`](../../terraform/main.tf), [`azapi_resource.addresses`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Verify the billing model, SKU and usage of this resource separately. [`azurerm_arc_kubernetes_cluster_extension.addons["arcnetworking"]`](../../terraform/main.tf), [`azurerm_arc_kubernetes_cluster_extension.addons["azuremonitor-containers"]`](../../terraform/main.tf), [`azurerm_arc_kubernetes_cluster_extension.addons["azurepolicy"]`](../../terraform/main.tf), [`azurerm_arc_kubernetes_cluster_extension.addons["flux"]`](../../terraform/main.tf), [`azurerm_resource_policy_assignment.unprivileged`](../../terraform/main.tf), [`azurerm_kubernetes_flux_configuration.baseline`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
