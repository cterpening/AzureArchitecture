# Cost estimate for `integration/event-hubs-functions-performance`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.63 | $201.52 | $2,418.20 |
| Including example usage | $7.01 | $213.34 | $2,560.07 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs.tf) | eastus | Capacity · Standard Throughput Unit (1 Hour) · 1,460 × $0.03 | $1.44 | $43.80 | $525.60 |
| [`azurerm_service_plan.main`](../../terraform/function-app.tf) | eastus | Capacity · Premium vCPU Duration (1 Hour) · 730 × $0.173 | $4.15 | $126.29 | $1,515.48 |
| [`azurerm_service_plan.main`](../../terraform/function-app.tf) | eastus | Capacity · Premium Memory Duration (1 GiB Hour) · 2,555 × $0.0123 | $1.03 | $31.43 | $377.12 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_storage_account.function`](../../terraform/storage.tf) | eastus | Example · Hot ZRS Data Stored (1 GB/Month) · 10 × $0.026 | $0.01 | $0.26 | $3.12 |
| [`azurerm_storage_account.function`](../../terraform/storage.tf) | eastus | Example · Hot ZRS Write Operations (10K) · 1 × $0.0625 | $0.002055 | $0.06 | $0.75 |

## Quantity assumptions

- `azurerm_eventhub_namespace.main` — Standard with 2 throughput units for 730 hours.
- `azurerm_service_plan.main` — Assume 730 EP1 worker-hours per plan at one vCPU and 3.5 GiB per worker.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_storage_account.function` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $6.63 | $201.60 | $2,419.17 |
| M (1×) | $7.01 | $213.34 | $2,560.07 |
| L (4×) | $9.31 | $283.31 | $3,399.68 |
| XL (10×) | $13.91 | $423.24 | $5,078.90 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Measure Event Hubs ingress events, retention overages and any extra scale hours. [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs.tf)
- Measure scale-out hours, storage, executions and connector charges. [`azurerm_service_plan.main`](../../terraform/function-app.tf)
- Measure executions, memory duration, scaling and storage for each function. [`azurerm_linux_function_app.main`](../../terraform/function-app.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.function`](../../terraform/storage.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
