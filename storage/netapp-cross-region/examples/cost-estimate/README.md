# Cost estimate for `storage/netapp-cross-region`

**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $79.23 | $2,410.00 | $28,920.05 |
| Including example usage | $79.69 | $2,423.80 | $29,085.65 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2, westus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_netapp_pool.primary`](../../terraform/netapp-cross-region.tf) | eastus2 | Capacity · Premium Capacity (1 GiB/Hour) · 2,990,080 × $0.000403 | $39.62 | $1,205.00 | $14,460.03 |
| [`azurerm_netapp_pool.secondary`](../../terraform/netapp-cross-region.tf) | westus2 | Capacity · Premium Capacity (1 GiB/Hour) · 2,990,080 × $0.000403 | $39.62 | $1,205.00 | $14,460.03 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_netapp_pool.primary` — 4 TiB per pool for 730 hours. Volumes share the pool charge.
- `azurerm_netapp_pool.secondary` — 4 TiB per pool for 730 hours. Volumes share the pool charge.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_monitor_diagnostic_setting.capacity_pool`](../../terraform/monitoring.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Quote NetApp backup storage, replication traffic and any cold-tier charges separately. [`azurerm_netapp_pool.primary`](../../terraform/netapp-cross-region.tf), [`azurerm_netapp_pool.secondary`](../../terraform/netapp-cross-region.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
