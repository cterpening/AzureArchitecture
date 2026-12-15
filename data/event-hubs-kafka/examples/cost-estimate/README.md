# Cost estimate for `data/event-hubs-kafka`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $3.12 | $94.90 | $1,138.80 |
| Including example usage | $3.58 | $108.93 | $1,307.21 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** Check archive counts after Capture starts. Empty intervals can write files. Replace any example storage volume and operation counts with measured usage. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_storage_account.capture`](../../terraform/event-hubs-kafka.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.capture`](../../terraform/event-hubs-kafka.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs-kafka.tf) | eastus2 | Capacity · Standard Throughput Unit (1 Hour) · 730 × $0.03 | $0.72 | $21.90 | $262.80 |
| [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs-kafka.tf) | eastus2 | Capacity · Standard Capture (1 Hour) · 730 × $0.1 | $2.40 | $73.00 | $876.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_storage_account.capture` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_eventhub_namespace.main` — Standard with 1 throughput unit for 730 hours. Includes Standard Capture.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $3.12 | $94.96 | $1,139.50 |
| M (1×) | $3.58 | $108.93 | $1,307.21 |
| L (4×) | $6.33 | $192.44 | $2,309.23 |
| XL (10×) | $11.82 | $359.44 | $4,313.28 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.capture`](../../terraform/event-hubs-kafka.tf)
- Measure Event Hubs ingress events, retention overages and any extra scale hours. [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs-kafka.tf)
- Measure Capture destination storage and write operations, including empty archives. Replace any existing examples instead of counting the same usage twice. [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs-kafka.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
