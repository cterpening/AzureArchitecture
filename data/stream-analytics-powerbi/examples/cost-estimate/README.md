# Cost estimate for `data/stream-analytics-powerbi`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.64 | $262.80 | $3,153.60 |
| Including example usage | $9.10 | $276.83 | $3,322.01 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_eventhub_namespace.main`](../../terraform/stream-analytics-powerbi.tf) | eastus2 | Capacity · Standard Throughput Unit (1 Hour) · 730 × $0.03 | $0.72 | $21.90 | $262.80 |
| [`azurerm_storage_account.main`](../../terraform/stream-analytics-powerbi.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.main`](../../terraform/stream-analytics-powerbi.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_stream_analytics_job.main`](../../terraform/stream-analytics-powerbi.tf) | eastus2 | Capacity · Standard Streaming Unit (1 Hour) · 2,190 × $0.11 | $7.92 | $240.90 | $2,890.80 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_eventhub_namespace.main` — Standard with 1 throughput unit for 730 hours.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_stream_analytics_job.main` — Assumes Standard streaming capacity for 2,190 unit-hours.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $8.64 | $262.86 | $3,154.30 |
| M (1×) | $9.10 | $276.83 | $3,322.01 |
| L (4×) | $11.85 | $360.34 | $4,324.03 |
| XL (10×) | $17.34 | $527.34 | $6,328.08 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Measure Event Hubs ingress events, retention overages and any extra scale hours. [`azurerm_eventhub_namespace.main`](../../terraform/stream-analytics-powerbi.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/stream-analytics-powerbi.tf)
- Verify streaming tier, scaling and uptime. Add source and destination operations. [`azurerm_stream_analytics_job.main`](../../terraform/stream-analytics-powerbi.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
