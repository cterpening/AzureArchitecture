# Cost estimate for `devops/cicd-pipeline-azure-devops`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.86 | $26.07 | $312.81 |
| Including example usage | $1.24 | $37.86 | $454.26 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_service_plan.main`](../../terraform/app-service.tf) | eastus | Capacity · B1 (1 Hour) · 730 × $0.017 | $0.41 | $12.41 | $148.92 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_application_insights_standard_web_test.main`](../../terraform/monitoring.tf) | eastus | Capacity · Standard Web Test Execution (1) · 17,520 × $0.0005 | $0.29 | $8.76 | $105.12 |
| [`azurerm_mssql_database.main`](../../terraform/sql-database.tf) | eastus | Capacity · B DTU (1/Day) · 30.416667 × $0.161 | $0.16 | $4.90 | $58.77 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0208 | $0.01 | $0.21 | $2.50 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |

## Quantity assumptions

- `azurerm_service_plan.main` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_application_insights_standard_web_test.main` — Assume enabled checks every 300 seconds in 2 locations.
- `azurerm_mssql_database.main` — Basic standalone database billed in database-days.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.86 | $26.14 | $313.67 |
| M (1×) | $1.24 | $37.86 | $454.26 |
| L (4×) | $3.54 | $107.72 | $1,292.63 |
| XL (10×) | $8.14 | $247.45 | $2,969.37 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check the enabled flag and instance count in the release plan. Exclude disabled instances and size each active copy. [`azurerm_role_definition.apiops_publisher`](../../terraform/apiops.tf), [`azurerm_role_assignment.apiops_publisher`](../../terraform/apiops.tf), [`azurerm_role_definition.apiops_group_lookup`](../../terraform/apiops.tf), [`azurerm_role_assignment.apiops_group_lookup`](../../terraform/apiops.tf)
- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.main`](../../terraform/app-service.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify actual probe frequency, retries and test locations. [`azurerm_application_insights_standard_web_test.main`](../../terraform/monitoring.tf)
- Check monitored time series, evaluation frequency and notifications. [`azurerm_monitor_metric_alert.high_cpu`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.high_memory`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.http_5xx`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.response_time`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.sql_dtu`](../../terraform/monitoring.tf)
- Verify DTU tier, extra storage, replicas and backup retention. [`azurerm_mssql_database.main`](../../terraform/sql-database.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/storage.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
