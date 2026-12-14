# Cost estimate for `storage/azure-elastic-san`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $2.69 | $81.92 | $983.04 |
| Including example usage | $3.15 | $95.72 | $1,148.64 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_elastic_san.main`](../../terraform/azure-elastic-san.tf) | eastus2 | Capacity · Premium LRS Provisioned Base Unit (1 GiB/Month) · 1,024 × $0.08 | $2.69 | $81.92 | $983.04 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_elastic_san.main` — 1 TiB of Premium LRS base capacity per SAN, converted to GiB for the full month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The Premium LRS Elastic SAN provisions 1 TiB of base capacity. Apply its base capacity rate for the provisioned period and add only configured expansion TiB. The 256 GiB volume draws from that base allocation.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $2.69 | $81.92 | $983.04 |
| M (1×) | $3.15 | $95.72 | $1,148.64 |
| L (4×) | $5.87 | $178.52 | $2,142.24 |
| XL (10×) | $11.31 | $344.12 | $4,129.44 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Price any capacity-only expansion in GiB, snapshots, private connectivity and transfers. [`azurerm_elastic_san.main`](../../terraform/azure-elastic-san.tf)
- Sum member volume sizes across groups once when sizing the parent SAN. [`azurerm_elastic_san_volume_group.main`](../../terraform/azure-elastic-san.tf)
- Compare volume GiB with available SAN capacity and include only expansion beyond the priced base allocation. [`azurerm_elastic_san_volume.main`](../../terraform/azure-elastic-san.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
