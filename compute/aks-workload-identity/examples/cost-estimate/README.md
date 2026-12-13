# Cost estimate for `compute/aks-workload-identity`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.61 | $140.16 | $1,681.92 |
| Including example usage | $5.06 | $153.99 | $1,847.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-workload-identity.tf) | eastus2 | Capacity · D2s v3 (1 Hour) · 1,460 × $0.096 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_key_vault.kv`](../../terraform/aks-workload-identity.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_kubernetes_cluster.aks` — Linux compute for 1,460 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_key_vault.kv` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.law` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-workload-identity.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-workload-identity.tf)
- Check AKS ingress, load balancers, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.aks`](../../terraform/aks-workload-identity.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.kv`](../../terraform/aks-workload-identity.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
