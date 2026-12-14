# Cost estimate for `integration/logic-apps-enterprise`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.94 | $484.98 | $5,819.71 |
| Including example usage | $16.41 | $499.01 | $5,988.11 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_servicebus_namespace.main`](../../terraform/logic-apps-enterprise.tf) | eastus2 | Capacity · Standard Base Unit (1/Hour) · 730 × $0.013441 | $0.32 | $9.81 | $117.74 |
| [`azurerm_storage_account.logic_apps`](../../terraform/logic-apps-enterprise.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.logic_apps`](../../terraform/logic-apps-enterprise.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_service_plan.logic_apps`](../../terraform/logic-apps-enterprise.tf) | eastus2 | Capacity · Standard vCPU Duration (1 Hour) · 730 × $0.192 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_service_plan.logic_apps`](../../terraform/logic-apps-enterprise.tf) | eastus2 | Capacity · Standard Memory Duration (1 GiB Hour) · 2,555 × $0.0137 | $1.15 | $35.00 | $420.04 |
| [`azurerm_logic_app_integration_account.main`](../../terraform/logic-apps-enterprise.tf) | eastus2 | Capacity · Basic Unit (1/Month) · 1 × $300.0 | $9.86 | $300.00 | $3,600.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_servicebus_namespace.main` — One Standard subscription base charge over 730 hours.
- `azurerm_storage_account.logic_apps` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_service_plan.logic_apps` — Assume 730 WS1 worker-hours per plan at one vCPU and 3.5 GiB per worker.
- `azurerm_logic_app_integration_account.main` — Integration account provisioned for one month.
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
| S (0.25×) | $15.95 | $485.03 | $5,820.41 |
| M (1×) | $16.41 | $499.01 | $5,988.11 |
| L (4×) | $19.15 | $582.51 | $6,990.14 |
| XL (10×) | $24.64 | $749.52 | $8,994.19 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check existing subscription base charges, brokered connections and messaging operations. [`azurerm_servicebus_namespace.main`](../../terraform/logic-apps-enterprise.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.logic_apps`](../../terraform/logic-apps-enterprise.tf)
- Measure scale-out hours, storage, executions and connector charges. [`azurerm_service_plan.logic_apps`](../../terraform/logic-apps-enterprise.tf)
- Check connector operations, storage and any workflow overages. [`azurerm_logic_app_standard.main`](../../terraform/logic-apps-enterprise.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
