# Cost estimate for `integration/event-driven-architecture`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.32 | $9.81 | $117.74 |
| Including example usage | $0.73 | $22.14 | $265.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_eventgrid_topic.main`](../../terraform/event-grid.tf) | eastus | Example · Standard Operations (100K) · 1 × $0.0 + 9 × $0.06 | $0.02 | $0.54 | $6.48 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_servicebus_namespace.main`](../../terraform/service-bus.tf) | eastus | Capacity · Standard Base Unit (1/Hour) · 730 × $0.013441 | $0.32 | $9.81 | $117.74 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0208 | $0.01 | $0.21 | $2.50 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |

## Quantity assumptions

- `azurerm_eventgrid_topic.main` — Example. 1 million monthly operations in total. Apply the allowance once across topics and domains.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_servicebus_namespace.main` — One Standard subscription base charge over 730 hours.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `IoT_EventGrid` — `Operations100K`
- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.33 | $9.97 | $119.69 |
| M (1×) | $0.73 | $22.14 | $265.68 |
| L (4×) | $3.08 | $93.80 | $1,125.65 |
| XL (10×) | $7.80 | $237.13 | $2,845.58 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Measure publish, delivery, filtering and retry operations. Check the shared free tier. [`azurerm_eventgrid_topic.main`](../../terraform/event-grid.tf)
- Supply function execution count, duration, memory and applicable grants. [`azurerm_service_plan.flex["eg"]`](../../terraform/function-apps.tf), [`azurerm_service_plan.flex["sb"]`](../../terraform/function-apps.tf)
- Supply Flex Consumption executions, memory duration and always-ready instance usage. [`azurerm_function_app_flex_consumption.eventgrid_processor`](../../terraform/function-apps.tf), [`azurerm_function_app_flex_consumption.servicebus_processor`](../../terraform/function-apps.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Count workflow triggers, actions, connector calls and stored history. [`azurerm_logic_app_workflow.main`](../../terraform/logic-apps.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check existing subscription base charges, brokered connections and messaging operations. [`azurerm_servicebus_namespace.main`](../../terraform/service-bus.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/storage.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
