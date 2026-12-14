# Cost estimate for `storage/managed-disks-zrs`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.17 | $126.72 | $1,520.64 |
| Including example usage | $4.62 | $140.52 | $1,686.24 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_managed_disk.zrs_os`](../../terraform/managed-disks-zrs.tf) | eastus2 | Capacity · P10 ZRS Disk (1/Month) · 1 × $26.88 | $0.88 | $26.88 | $322.56 |
| [`azurerm_managed_disk.zrs_data`](../../terraform/managed-disks-zrs.tf) | eastus2 | Capacity · P20 ZRS Disk (1/Month) · 1 × $99.84 | $3.28 | $99.84 | $1,198.08 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_managed_disk.zrs_os` — Monthly managed disk count of 1 on the 128 GiB P10 ZRS tier.
- `azurerm_managed_disk.zrs_data` — Monthly managed disk count of 1 on the 512 GiB P20 ZRS tier.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $4.17 | $126.72 | $1,520.64 |
| M (1×) | $4.62 | $140.52 | $1,686.24 |
| L (4×) | $7.34 | $223.32 | $2,679.84 |
| XL (10×) | $12.79 | $388.92 | $4,667.04 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check transactions, burst fees, disk sharing, snapshots and backup separately. [`azurerm_managed_disk.zrs_os`](../../terraform/managed-disks-zrs.tf), [`azurerm_managed_disk.zrs_data`](../../terraform/managed-disks-zrs.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
