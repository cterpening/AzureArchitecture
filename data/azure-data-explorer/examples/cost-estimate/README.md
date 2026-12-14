# Cost estimate for `data/azure-data-explorer`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $3.58 | $108.77 | $1,305.24 |
| Including example usage | $4.03 | $122.57 | $1,470.84 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_kusto_cluster.main`](../../terraform/azure-data-explorer.tf) | eastus2 | Capacity · D11 v2/DS11 v2 (1 Hour) · 730 × $0.149 | $3.58 | $108.77 | $1,305.24 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_kusto_cluster.main` — 730 Linux VM hours. One Data Explorer developer node per cluster. The development tier has no service markup.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

One Dev D11 v2 node is priced at 730 hours with no development tier service markup. Verify running hours and VM availability. Measure compressed ingestion, 30 days of retained data and seven days of hot cache.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $3.58 | $108.77 | $1,305.24 |
| M (1×) | $4.03 | $122.57 | $1,470.84 |
| L (4×) | $6.75 | $205.37 | $2,464.44 |
| XL (10×) | $12.20 | $370.97 | $4,451.64 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check actual uptime, support for this VM size, storage for retained data, networking and load balancing. [`azurerm_kusto_cluster.main`](../../terraform/azure-data-explorer.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- The saved D11 v2/DS11 v2 rate ends at 2027-01-31T23:59:00Z. Refresh it for later usage. The yearly figure assumes the snapshot price for all 12 months.
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
