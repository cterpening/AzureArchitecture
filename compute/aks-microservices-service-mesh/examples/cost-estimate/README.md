# Cost estimate for `compute/aks-microservices-service-mesh`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $11.60 | $352.91 | $4,234.95 |
| Including example usage | $11.98 | $364.44 | $4,373.31 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_registry.main`](../../terraform/acr.tf) | eastus | Capacity · Premium Registry Unit (1/Day) · 30.416667 × $1.6666 | $1.67 | $50.69 | $608.31 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf) | eastus | Capacity · D4s v3 (1 Hour) · 730 × $0.192 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf) | eastus | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks.tf) | eastus | Capacity · D4s v3 (1 Hour) · 730 × $0.192 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |

## Quantity assumptions

- `azurerm_container_registry.main` — Registry count of 1 for a full month in the primary region.
- `azurerm_kubernetes_cluster.main` — Linux compute for 730 total instance-hours. AKS default pool at minimum capacity. Nodes are separate from cluster management.
- `azurerm_kubernetes_cluster.main` — Assume one AKS-managed Standard regional load balancer with one outbound rule per cluster for 730 egress hours.
- `azurerm_kubernetes_cluster.main` — Assume one AKS-managed Standard static public IPv4 address per cluster for 730 egress hours.
- `azurerm_kubernetes_cluster_node_pool.user` — Linux compute for 730 total instance-hours. AKS additional pool at minimum capacity. Nodes are separate from cluster management.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $11.60 | $352.92 | $4,235.04 |
| M (1×) | $11.98 | $364.44 | $4,373.31 |
| L (4×) | $14.25 | $433.53 | $5,202.39 |
| XL (10×) | $18.80 | $571.71 | $6,860.55 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.main`](../../terraform/acr.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf), [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks.tf)
- Replace the AKS default pool baseline with actual autoscaled node-hours. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Verify the default outbound load balancer and managed IP in the node resource group. Add processed GB and any extra rules above five, addresses or ingress resources. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Check AKS ingress, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Replace the AKS additional pool baseline with actual autoscaled node-hours. [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
