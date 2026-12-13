# Cost estimate for `compute/functions-premium-event-driven`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.12 | $155.74 | $1,868.87 |
| Including example usage | $5.58 | $169.77 | $2,037.28 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_storage_account.main`](../../terraform/functions-premium-event-driven.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.main`](../../terraform/functions-premium-event-driven.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_servicebus_namespace.main`](../../terraform/functions-premium-event-driven.tf) | eastus2 | Capacity · Standard Base Unit (1/Hour) · 730 × $0.013441 | $0.32 | $9.81 | $117.74 |
| [`azurerm_service_plan.main`](../../terraform/functions-premium-event-driven.tf) | eastus2 | Capacity · Premium vCPU Duration (1 Hour) · 730 × $0.16 | $3.84 | $116.80 | $1,401.60 |
| [`azurerm_service_plan.main`](../../terraform/functions-premium-event-driven.tf) | eastus2 | Capacity · Premium Memory Duration (1 GiB Hour) · 2,555 × $0.0114 | $0.96 | $29.13 | $349.52 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_servicebus_namespace.main` — One Standard subscription base charge over 730 hours.
- `azurerm_service_plan.main` — Assume 730 EP1 worker-hours per plan at one vCPU and 3.5 GiB per worker.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/functions-premium-event-driven.tf)
- Check existing subscription base charges, brokered connections and messaging operations. [`azurerm_servicebus_namespace.main`](../../terraform/functions-premium-event-driven.tf)
- Measure scale-out hours, storage, executions and connector charges. [`azurerm_service_plan.main`](../../terraform/functions-premium-event-driven.tf)
- Measure executions, memory duration, scaling and storage for each function. [`azurerm_linux_function_app.main`](../../terraform/functions-premium-event-driven.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
