# Cost estimate for `database/azure-cosmosdb-cassandra`

**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.54 | $46.72 | $560.64 |
| Including example usage | $1.99 | $60.52 | $726.24 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_cosmosdb_account.main`](../../terraform/azure-cosmosdb-cassandra.tf) | eastus2 | Capacity · 100 RU/s (1/Hour) · 2,920 × $0.008 | $0.77 | $23.36 | $280.32 |
| [`azurerm_cosmosdb_account.main`](../../terraform/azure-cosmosdb-cassandra.tf) | westus2 | Capacity · 100 RU/s (1/Hour) · 2,920 × $0.008 | $0.77 | $23.36 | $280.32 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_cosmosdb_account.main` — 400 RU/s of shared keyspace throughput in eastus2 for 730 hours. Single write region.
- `azurerm_cosmosdb_account.main` — 400 RU/s of shared keyspace throughput in westus2 for 730 hours. Single write region.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The Cassandra keyspace shares 400 RU/s across its tables. Model four 100 RU/s blocks per running hour in each of East US 2 and West US 2 under single-write pricing. Add regional storage and replication traffic.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $1.54 | $46.72 | $560.64 |
| M (1×) | $1.99 | $60.52 | $726.24 |
| L (4×) | $4.71 | $143.32 | $1,719.84 |
| XL (10×) | $10.16 | $308.92 | $3,707.04 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add data and indexes in each region, replication transfer, any dedicated table throughput and backup overages. [`azurerm_cosmosdb_account.main`](../../terraform/azure-cosmosdb-cassandra.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
