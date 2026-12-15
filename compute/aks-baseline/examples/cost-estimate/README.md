# Cost estimate for `compute/aks-baseline`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $31.43 | $956.14 | $11,473.63 |
| Including example usage | $31.89 | $969.94 | $11,639.23 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-cluster.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 2,190 × $0.192 | $13.82 | $420.48 | $5,045.76 |
| [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-cluster.tf) | eastus2 | Capacity · Standard Uptime SLA (1 Hour) · 730 × $0.1 | $2.40 | $73.00 | $876.00 |
| [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-cluster.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-cluster.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks-cluster.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 2,190 × $0.192 | $13.82 | $420.48 | $5,045.76 |
| [`azurerm_container_registry.acr`](../../terraform/container-registry.tf) | eastus2 | Capacity · Standard Registry Unit (1/Day) · 30.416667 × $0.6666 | $0.67 | $20.28 | $243.31 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_kubernetes_cluster.aks` — Linux compute for 2,190 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_kubernetes_cluster.aks` — Standard AKS management for 730 cluster-hours.
- `azurerm_kubernetes_cluster.aks` — Assume one AKS-managed Standard regional load balancer with one outbound rule per cluster for 730 egress hours.
- `azurerm_kubernetes_cluster.aks` — Assume one AKS-managed Standard static public IPv4 address per cluster for 730 egress hours.
- `azurerm_kubernetes_cluster_node_pool.user` — Linux compute for 2,190 total instance-hours. AKS additional pool at minimum capacity. Nodes are separate from cluster management.
- `azurerm_container_registry.acr` — Registry count of 1 for a full month in the primary region.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $31.43 | $956.14 | $11,473.63 |
| M (1×) | $31.89 | $969.94 | $11,639.23 |
| L (4×) | $34.61 | $1,052.74 | $12,632.83 |
| XL (10×) | $40.05 | $1,218.34 | $14,620.03 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-cluster.tf), [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks-cluster.tf)
- Verify the default outbound load balancer and managed IP in the node resource group. Add processed GB and any extra rules above five, addresses or ingress resources. [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-cluster.tf)
- Check AKS ingress, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-cluster.tf)
- Replace the AKS additional pool baseline with actual autoscaled node-hours. [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks-cluster.tf)
- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.acr`](../../terraform/container-registry.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
