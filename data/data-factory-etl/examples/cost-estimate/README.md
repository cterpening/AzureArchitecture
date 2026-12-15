# Cost estimate for `data/data-factory-etl`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.97 | $29.43 | $353.21 |
| Including example usage | $1.80 | $54.63 | $655.59 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_storage_account.raw`](../../terraform/data-factory-etl.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.curated`](../../terraform/data-factory-etl.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_mssql_database.main`](../../terraform/data-factory-etl.tf) | eastus2 | Capacity · S1 DTUs (1/Day) · 30.416667 × $0.9677 | $0.97 | $29.43 | $353.21 |
| [`azurerm_key_vault.main`](../../terraform/data-factory-etl.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_data_factory.main`](../../terraform/data-factory-etl.tf) | eastus2 | Example · Cloud Orchestration Activity Run (1K) · 1 × $1.0 | $0.03 | $1.00 | $12.00 |
| [`azurerm_data_factory.main`](../../terraform/data-factory-etl.tf) | eastus2 | Example · Cloud Data Movement (1 Hour) · 40 × $0.25 | $0.33 | $10.00 | $120.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_storage_account.raw` — Example assumes 10 GB of Hot LRS hierarchical data per account accessed through the Data Lake API.
- `azurerm_storage_account.curated` — Example assumes 10 GB of Hot LRS hierarchical data per account accessed through the Data Lake API.
- `azurerm_mssql_database.main` — S1 standalone database billed in database-days.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_data_factory.main` — Example assumes 1,000 activity runs per factory per month on public Azure Integration Runtime.
- `azurerm_data_factory.main` — Example assumes 10 hours of copy activity at four data integration units per factory per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Starter_AzureActivities` — `Quantity`
- `Starter_AzureCopy` — `Quantity`
- `Starter_LakeHotLRS` — `Quantity`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $1.06 | $32.28 | $387.40 |
| M (1×) | $1.80 | $54.63 | $655.59 |
| L (4×) | $5.64 | $171.63 | $2,059.51 |
| XL (10×) | $13.34 | $405.61 | $4,867.37 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check the API and access tier. Measure average stored GB and add reads, writes, directory operations, SFTP time and transfer separately. [`azurerm_storage_account.raw`](../../terraform/data-factory-etl.tf), [`azurerm_storage_account.curated`](../../terraform/data-factory-etl.tf)
- Verify DTU tier, extra storage, replicas and backup retention. [`azurerm_mssql_database.main`](../../terraform/data-factory-etl.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/data-factory-etl.tf)
- Count activity, trigger and debug runs. For each copy, round billed time up to the minute before multiplying by data integration units. Add other execution time, managed VNet, self-hosted runtime, data flows and external compute separately. [`azurerm_data_factory.main`](../../terraform/data-factory-etl.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
