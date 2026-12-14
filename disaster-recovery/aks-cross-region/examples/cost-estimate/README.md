# Cost estimate for `disaster-recovery/aks-cross-region`

**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $30.98 | $942.34 | $11,308.14 |
| Including example usage | $31.43 | $956.14 | $11,473.74 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2, westus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_registry.main`](../../terraform/aks-cross-region.tf) | eastus2 | Capacity · Premium Registry Unit (1/Day) · 30.416667 × $1.6666 | $1.67 | $50.69 | $608.31 |
| [`azurerm_container_registry.main`](../../terraform/aks-cross-region.tf) | westus2 | Capacity · Premium Registry Replication Unit (1/Day) · 30.416667 × $1.6666 | $1.67 | $50.69 | $608.31 |
| [`azurerm_kubernetes_cluster.primary`](../../terraform/aks-cross-region.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 2,190 × $0.192 | $13.82 | $420.48 | $5,045.76 |
| [`azurerm_kubernetes_cluster.secondary`](../../terraform/aks-cross-region.tf) | westus2 | Capacity · D4s v3 (1 Hour) · 2,190 × $0.192 | $13.82 | $420.48 | $5,045.76 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_container_registry.main` — Registry count of 1 for a full month in the primary region.
- `azurerm_container_registry.main` — Premium replica count of 1 in westus2 for a full month.
- `azurerm_kubernetes_cluster.primary` — Linux compute for 2,190 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_kubernetes_cluster.secondary` — Linux compute for 2,190 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $30.98 | $942.34 | $11,308.14 |
| M (1×) | $31.43 | $956.14 | $11,473.74 |
| L (4×) | $34.16 | $1,038.94 | $12,467.34 |
| XL (10×) | $39.60 | $1,204.54 | $14,454.54 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_role_assignment.kubelet_pull`](../../terraform/aks-cross-region.tf)
- Add excess registry storage, replica storage, build tasks and cross-region transfers. [`azurerm_container_registry.main`](../../terraform/aks-cross-region.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.primary`](../../terraform/aks-cross-region.tf), [`azurerm_kubernetes_cluster.secondary`](../../terraform/aks-cross-region.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.primary`](../../terraform/aks-cross-region.tf), [`azurerm_kubernetes_cluster.secondary`](../../terraform/aks-cross-region.tf)
- Check AKS ingress, load balancers, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.primary`](../../terraform/aks-cross-region.tf), [`azurerm_kubernetes_cluster.secondary`](../../terraform/aks-cross-region.tf)
- Check DNS queries, monitored endpoints, probe protocol and interval. [`azurerm_traffic_manager_profile.main`](../../terraform/aks-cross-region.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check table-specific included retention and add chargeable retained GB-months. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
