# Cost estimate for `data/data-factory-etl`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.97 | $29.43 | $353.21 |
| Including example usage | $1.42 | $43.26 | $519.17 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_mssql_database.main`](../../terraform/data-factory-etl.tf) | eastus2 | Capacity · S1 DTUs (1/Day) · 30.416667 × $0.9677 | $0.97 | $29.43 | $353.21 |
| [`azurerm_key_vault.main`](../../terraform/data-factory-etl.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_mssql_database.main` — S1 standalone database billed in database-days.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Verify hierarchical namespace and price Data Lake capacity, file operations and reads. [`azurerm_storage_account.raw`](../../terraform/data-factory-etl.tf), [`azurerm_storage_account.curated`](../../terraform/data-factory-etl.tf)
- Verify DTU tier, extra storage, replicas and backup retention. [`azurerm_mssql_database.main`](../../terraform/data-factory-etl.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/data-factory-etl.tf)
- Measure Data Factory activity runs and DIU-hours by runtime type. [`azurerm_data_factory.main`](../../terraform/data-factory-etl.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
