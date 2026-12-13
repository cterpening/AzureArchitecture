# Cost estimate for `integration/azure-event-grid`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.48 | $14.57 | $174.89 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_eventgrid_topic.main`](../../terraform/azure-event-grid.tf) | eastus2 | Example · Standard Operations (100K) · 1 × $0.0 + 9 × $0.06 | $0.02 | $0.54 | $6.48 |
| [`azurerm_storage_account.main`](../../terraform/azure-event-grid.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.main`](../../terraform/azure-event-grid.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_eventgrid_topic.main` — Example. 1 million monthly operations in total. Apply the allowance once across topics and domains.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Measure publish, delivery, filtering and retry operations. Check the shared free tier. [`azurerm_eventgrid_topic.main`](../../terraform/azure-event-grid.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/azure-event-grid.tf)
- Measure storage queue operations and message volume separately from blobs. [`azurerm_storage_queue.main`](../../terraform/azure-event-grid.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
