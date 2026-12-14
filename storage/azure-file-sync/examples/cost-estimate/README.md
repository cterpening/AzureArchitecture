# Cost estimate for `storage/azure-file-sync`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.64 | $19.42 | $232.98 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_storage_account.main`](../../terraform/azure-file-sync.tf) | eastus2 | Example · LRS Data Stored (1 GB/Month) · 10 × $0.06 | $0.02 | $0.60 | $7.20 |
| [`azurerm_storage_account.main`](../../terraform/azure-file-sync.tf) | eastus2 | Example · LRS Write Operations (10K) · 1 × $0.015 | $0.000493 | $0.02 | $0.18 |
| [`azurerm_storage_sync.main`](../../terraform/azure-file-sync.tf) | eastus2 | Example · Standard Server (1/Month) · 1 × $5.0 | $0.16 | $5.00 | $60.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_storage_account.main` — Example assumes standard Files v2 on the account, independent of the share quota with 10 GB and 10,000 writes per account monthly.
- `azurerm_storage_sync.main` — Example assumes two servers per sync service, one included.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`
- `Storage_AzureFileSync` — `RegisteredServerCount`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.01 | $0.15 | $1.85 |
| M (1×) | $0.64 | $19.42 | $232.98 |
| L (4×) | $4.41 | $134.06 | $1,608.72 |
| XL (10×) | $11.95 | $363.35 | $4,360.20 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/azure-file-sync.tf)
- Confirm file tier, stored GB, snapshots and transactions. Quota is a limit. [`azurerm_storage_share.main`](../../terraform/azure-file-sync.tf)
- Verify registered servers, Azure Files usage, cloud tiering and transfer. [`azurerm_storage_sync.main`](../../terraform/azure-file-sync.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
