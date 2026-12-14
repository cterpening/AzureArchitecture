# Cost estimate for `compute/azure-vmss-autoscale`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.61 | $140.16 | $1,681.92 |
| Including example usage | $5.06 | $153.96 | $1,847.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_linux_virtual_machine_scale_set.main`](../../terraform/azure-vmss-autoscale.tf) | eastus2 | Capacity · D2s v3 (1 Hour) · 1,460 × $0.096 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_linux_virtual_machine_scale_set.main` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $4.61 | $140.16 | $1,681.92 |
| M (1×) | $5.06 | $153.96 | $1,847.52 |
| L (4×) | $7.78 | $236.76 | $2,841.12 |
| XL (10×) | $13.23 | $402.36 | $4,828.32 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine_scale_set.main`](../../terraform/azure-vmss-autoscale.tf)
- Replace configured scale set capacity with observed instance-hours after scaling. [`azurerm_linux_virtual_machine_scale_set.main`](../../terraform/azure-vmss-autoscale.tf)
- Use actual hours at each scale level instead of a steady worker count. [`azurerm_monitor_autoscale_setting.main`](../../terraform/azure-vmss-autoscale.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
