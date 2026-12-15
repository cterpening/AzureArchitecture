# Cost estimate for `integration/azure-event-grid`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.48 | $14.54 | $174.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_eventgrid_topic.main`](../../terraform/azure-event-grid.tf) | eastus2 | Example · Standard Operations (100K) · 1 × $0.0 + 9 × $0.06 | $0.02 | $0.54 | $6.48 |
| [`azurerm_storage_queue.main`](../../terraform/azure-event-grid.tf) | eastus2 | Example · LRS Class 1 Operations (10K) · 50 × $0.004 | $0.01 | $0.20 | $2.40 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_eventgrid_topic.main` — Example. 1 million monthly operations in total. Apply the allowance once across topics and domains.
- `azurerm_storage_queue.main` — 500,000 small events published and delivered once each use one million Event Grid operations. Enter 500,000 queue writes before conversion to 10,000-operation units. No retries or filtering.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `IoT_EventGrid` — `Operations100K`
- `Mgmt_LogAnalytics` — `IngestedGB`
- `Starter_QueuePuts` — `Quantity`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.004603 | $0.14 | $1.68 |
| M (1×) | $0.48 | $14.54 | $174.48 |
| L (4×) | $3.28 | $99.74 | $1,196.88 |
| XL (10×) | $8.88 | $270.14 | $3,241.68 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Measure publish, delivery, filtering and retry operations. Check the shared free tier. [`azurerm_eventgrid_topic.main`](../../terraform/azure-event-grid.tf)
- Measure retained queue GB from actual message sizes and time in the backlog. [`azurerm_storage_account.main`](../../terraform/azure-event-grid.tf)
- Add queue reads, deletes, metadata operations and any other billable I/O. [`azurerm_storage_queue.main`](../../terraform/azure-event-grid.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
