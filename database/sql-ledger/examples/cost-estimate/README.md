# Cost estimate for `database/sql-ledger`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $7.46 | $227.02 | $2,724.25 |
| Including example usage | $7.93 | $241.29 | $2,895.47 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** The license type is unspecified. With SQL licensing included the medium example costs $387.24 per month. Confirm license eligibility and the provisioned data limit. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_storage_account.ledger_digests`](../../terraform/sql.tf) | eastus2 | Example · Hot GRS Data Stored (1 GB/Month) · 10 × $0.0368 | $0.01 | $0.37 | $4.42 |
| [`azurerm_storage_account.ledger_digests`](../../terraform/sql.tf) | eastus2 | Example · Hot GRS Write Operations (10K) · 1 × $0.1 | $0.003288 | $0.10 | $1.20 |
| [`azurerm_mssql_database.main`](../../terraform/sql.tf) | eastus2 | Capacity · vCore (1 Hour) · 1,460 × $0.152217 | $7.31 | $222.24 | $2,666.84 |
| [`azurerm_mssql_database.main`](../../terraform/sql.tf) | eastus2 | Capacity · General Purpose Data Stored (1 GB/Month) · 41.6 × $0.115 | $0.16 | $4.78 | $57.41 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_storage_account.ledger_digests` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_mssql_database.main` — GP_Gen5_2 with 2 vCores for 730 hours.
- `azurerm_mssql_database.main` — Assume non-zone-redundant storage at the default 32 GB data limit plus 9.6 GB of log storage per database.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $7.47 | $227.14 | $2,725.65 |
| M (1×) | $7.93 | $241.29 | $2,895.47 |
| L (4×) | $10.70 | $325.49 | $3,905.91 |
| XL (10×) | $16.24 | $493.90 | $5,926.81 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check table-specific included retention and add chargeable retained GB-months. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.ledger_digests`](../../terraform/sql.tf)
- Check backup allowances, I/O, redundancy and read replicas. [`azurerm_mssql_database.main`](../../terraform/sql.tf)
- SQL license type is unspecified. Only the regional compute rate is included for vCores. Verify the license type and add any separate license charge. [`azurerm_mssql_database.main`](../../terraform/sql.tf)
- Verify the maximum data size, 30% log allocation and zone redundancy. [`azurerm_mssql_database.main`](../../terraform/sql.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
