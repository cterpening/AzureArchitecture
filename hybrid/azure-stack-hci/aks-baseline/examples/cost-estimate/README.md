# Cost estimate for `hybrid/azure-stack-hci/aks-baseline`

**Partial · Log ingestion only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/baseline.tftest.hcl](../../terraform/tests/baseline.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The Azure Local cluster requests three A4_v2 control plane VMs and three A4_v2 Linux workers. Allocate their CPU, memory and storage against host capacity. Add incremental host licensing and extension usage without treating these as public Azure VMs.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.00 | $0.00 | $0.00 |
| M (1×) | $0.38 | $11.50 | $138.00 |
| L (4×) | $2.65 | $80.50 | $966.00 |
| XL (10×) | $7.18 | $218.50 | $2,622.00 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_role_assignment.operators`](../../terraform/main.tf)
- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.cluster`](../../terraform/main.tf), [`azapi_resource.provisioned`](../../terraform/main.tf), [`azapi_resource.addresses`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Identify the extension and count only incremental node capacity, licensed features and telemetry beyond the shared cluster estimate. [`azurerm_arc_kubernetes_cluster_extension.addons["arcnetworking"]`](../../terraform/main.tf), [`azurerm_arc_kubernetes_cluster_extension.addons["azuremonitor-containers"]`](../../terraform/main.tf), [`azurerm_arc_kubernetes_cluster_extension.addons["azurepolicy"]`](../../terraform/main.tf), [`azurerm_arc_kubernetes_cluster_extension.addons["flux"]`](../../terraform/main.tf)
- Use compliance results to count affected resources and size any remediation jobs or exported logs separately. [`azurerm_resource_policy_assignment.unprivileged`](../../terraform/main.tf)
- Inspect the manifests at the configured revision and size workloads by replica count, resource requests and persistent volume GiB. [`azurerm_kubernetes_flux_configuration.baseline`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
