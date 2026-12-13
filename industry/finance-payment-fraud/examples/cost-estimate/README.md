# Cost estimate for `industry/finance-payment-fraud`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $17.28 | $525.60 | $6,307.20 |
| Including example usage | $17.74 | $539.66 | $6,475.97 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_eventhub_namespace.main`](../../terraform/finance-payment-fraud.tf) | eastus2 | Capacity · Standard Throughput Unit (1 Hour) · 1,460 × $0.03 | $1.44 | $43.80 | $525.60 |
| [`azurerm_storage_account.main`](../../terraform/finance-payment-fraud.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.main`](../../terraform/finance-payment-fraud.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_key_vault.main`](../../terraform/finance-payment-fraud.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_stream_analytics_job.main`](../../terraform/finance-payment-fraud.tf) | eastus2 | Capacity · Standard Streaming Unit (1 Hour) · 4,380 × $0.11 | $15.84 | $481.80 | $5,781.60 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_eventhub_namespace.main` — Standard with 2 throughput units for 730 hours.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_stream_analytics_job.main` — Assumes Standard streaming capacity for 4,380 unit-hours.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Measure Event Hubs ingress events, retention overages and any extra scale hours. [`azurerm_eventhub_namespace.main`](../../terraform/finance-payment-fraud.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/finance-payment-fraud.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/finance-payment-fraud.tf)
- Verify streaming tier, scaling and uptime. Add source and destination operations. [`azurerm_stream_analytics_job.main`](../../terraform/finance-payment-fraud.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
