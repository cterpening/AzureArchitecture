# Cost estimate for `industry/iot-hub-architecture`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.72 | $173.92 | $2,087.04 |
| Including example usage | $6.14 | $186.71 | $2,240.50 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_cosmosdb_account.main`](../../terraform/cosmos-db.tf) | eastus | Capacity · 100 RU/s (1/Hour) · 5,840 × $0.008 | $1.54 | $46.72 | $560.64 |
| [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs.tf) | eastus | Capacity · Standard Throughput Unit (1 Hour) · 730 × $0.03 | $0.72 | $21.90 | $262.80 |
| [`azurerm_iothub.main`](../../terraform/iot-hub.tf) | eastus | Capacity · S1 Unit (1/Month) · 1 × $25.0 | $0.82 | $25.00 | $300.00 |
| [`azurerm_iothub_dps.main`](../../terraform/iot-hub.tf) | eastus | Example · S1 Operations (1K) · 10 × $0.1 | $0.03 | $1.00 | $12.00 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0208 | $0.01 | $0.21 | $2.50 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_stream_analytics_job.main`](../../terraform/stream-analytics.tf) | eastus | Capacity · Standard Streaming Unit (1 Hour) · 730 × $0.11 | $2.64 | $80.30 | $963.60 |

## Quantity assumptions

- `azurerm_cosmosdb_account.main` — 800 RU/s across explicitly provisioned databases and containers for 730 hours.
- `azurerm_eventhub_namespace.main` — Standard with 1 throughput unit for 730 hours.
- `azurerm_iothub.main` — Configured IoT Hub units for one month.
- `azurerm_iothub_dps.main` — Example. 10,000 provisioning operations per service per month.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_stream_analytics_job.main` — Assumes Standard streaming capacity for 730 unit-hours.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `IoT_IoTHubDeviceProvisioningService` — `ProvisioningOperations1K`
- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $5.73 | $174.24 | $2,090.90 |
| M (1×) | $6.14 | $186.71 | $2,240.50 |
| L (4×) | $8.53 | $259.57 | $3,114.86 |
| XL (10×) | $13.32 | $405.30 | $4,863.60 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add Cosmos transactional and analytical storage, backup and any zone surcharge. [`azurerm_cosmosdb_account.main`](../../terraform/cosmos-db.tf)
- Measure Event Hubs ingress events, retention overages and any extra scale hours. [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs.tf)
- Supply function execution count, duration, memory and applicable grants. [`azurerm_service_plan.functions`](../../terraform/functions.tf)
- Measure executions, memory duration, scaling and storage for each function. [`azurerm_linux_function_app.main`](../../terraform/functions.tf)
- Confirm daily message size, count, device twins and peak throughput against the hub quota. [`azurerm_iothub.main`](../../terraform/iot-hub.tf)
- Count registrations, retries and reprovisioning. [`azurerm_iothub_dps.main`](../../terraform/iot-hub.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Count chargeable notifications by channel and destination. [`azurerm_monitor_action_group.main`](../../terraform/monitoring.tf)
- Check monitored time series, evaluation frequency and notifications. [`azurerm_monitor_metric_alert.iothub_connection_failures`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.asa_input_events`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.asa_errors`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.eventhub_throttled`](../../terraform/monitoring.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/storage.tf)
- Price tier transitions, retrieval and retention penalties. [`azurerm_storage_management_policy.telemetry`](../../terraform/storage.tf)
- Verify streaming tier, scaling and uptime. Add source and destination operations. [`azurerm_stream_analytics_job.main`](../../terraform/stream-analytics.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
