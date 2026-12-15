# Cost estimate for `data/real-time-analytics-stream-analytics`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $10.33 | $314.13 | $3,769.61 |
| Including example usage | $10.79 | $328.15 | $3,937.78 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs.tf) | eastus2 | Capacity · Standard Throughput Unit (1 Hour) · 1,460 × $0.03 | $1.44 | $43.80 | $525.60 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_mssql_database.main`](../../terraform/sql-database.tf) | eastus2 | Capacity · S1 DTUs (1/Day) · 30.416667 × $0.9677 | $0.97 | $29.43 | $353.21 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_stream_analytics_job.main`](../../terraform/stream-analytics.tf) | eastus2 | Capacity · Standard Streaming Unit (1 Hour) · 2,190 × $0.11 | $7.92 | $240.90 | $2,890.80 |

## Quantity assumptions

- `azurerm_eventhub_namespace.main` — Standard with 2 throughput units for 730 hours.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_mssql_database.main` — S1 standalone database billed in database-days.
- `azurerm_storage_account.main` — Example assumes 10 GB of Hot LRS hierarchical data per account accessed through the Data Lake API.
- `azurerm_stream_analytics_job.main` — Assumes Standard streaming capacity for 2,190 unit-hours.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Blob versioning conflicts with the hierarchical namespace. Resolve the storage design before deployment and review retained data separately.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Starter_LakeHotLRS` — `Quantity`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $10.33 | $314.19 | $3,770.25 |
| M (1×) | $10.79 | $328.15 | $3,937.78 |
| L (4×) | $13.53 | $411.59 | $4,939.08 |
| XL (10×) | $19.02 | $578.47 | $6,941.69 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Measure Event Hubs ingress events, retention overages and any extra scale hours. [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify DTU tier, extra storage, replicas and backup retention. [`azurerm_mssql_database.main`](../../terraform/sql-database.tf)
- Check the API and access tier. Measure average stored GB and add reads, writes, directory operations, SFTP time and transfer separately. [`azurerm_storage_account.main`](../../terraform/storage.tf)
- Price tier transitions, retrieval and retention penalties. [`azurerm_storage_management_policy.main`](../../terraform/storage.tf)
- Verify streaming tier, scaling and uptime. Add source and destination operations. [`azurerm_stream_analytics_job.main`](../../terraform/stream-analytics.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
