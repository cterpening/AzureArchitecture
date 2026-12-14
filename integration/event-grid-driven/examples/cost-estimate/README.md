# Cost estimate for `integration/event-grid-driven`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.32 | $9.81 | $117.74 |
| Including example usage | $0.82 | $24.99 | $299.83 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_eventgrid_topic.orders+azurerm_eventgrid_domain.main`](../../terraform/event-grid-driven.tf) | eastus2 | Example · Standard Operations (100K) · 1 × $0.0 + 19 × $0.06 | $0.04 | $1.14 | $13.68 |
| [`azurerm_servicebus_namespace.main`](../../terraform/event-grid-driven.tf) | eastus2 | Capacity · Standard Base Unit (1/Hour) · 730 × $0.013441 | $0.32 | $9.81 | $117.74 |
| [`azurerm_storage_account.func`](../../terraform/event-grid-driven.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.func`](../../terraform/event-grid-driven.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_eventgrid_topic.orders+azurerm_eventgrid_domain.main` — Example. 2 million monthly operations in total. Apply the allowance once across topics and domains.
- `azurerm_servicebus_namespace.main` — One Standard subscription base charge over 730 hours.
- `azurerm_storage_account.func` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `IoT_EventGrid` — `Operations100K`
- `Mgmt_LogAnalytics` — `IngestedGB`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.33 | $10.11 | $121.33 |
| M (1×) | $0.82 | $24.99 | $299.83 |
| L (4×) | $3.69 | $112.09 | $1,345.06 |
| XL (10×) | $9.41 | $286.29 | $3,435.50 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Measure publish, delivery, filtering and retry operations. Check the shared free tier. [`azurerm_eventgrid_topic.orders+azurerm_eventgrid_domain.main`](../../terraform/event-grid-driven.tf)
- Include this topic's published and delivered events in the parent domain count and apply the shared allowance once. [`azurerm_eventgrid_domain_topic.inventory`](../../terraform/event-grid-driven.tf)
- Check existing subscription base charges, brokered connections and messaging operations. [`azurerm_servicebus_namespace.main`](../../terraform/event-grid-driven.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.func`](../../terraform/event-grid-driven.tf)
- Supply function execution count, duration, memory and applicable grants. [`azurerm_service_plan.func`](../../terraform/event-grid-driven.tf)
- Measure executions, memory duration, scaling and storage for each function. [`azurerm_linux_function_app.dlq`](../../terraform/event-grid-driven.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
