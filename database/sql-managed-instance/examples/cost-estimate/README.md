# Cost estimate for `database/sql-managed-instance`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.73 | $448.16 | $5,377.88 |
| Including example usage | $15.19 | $461.99 | $5,543.84 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_key_vault.main`](../../terraform/sql-managed-instance.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_mssql_managed_instance.main`](../../terraform/sql-managed-instance.tf) | eastus2 | Capacity · vCore (1 Hour) · 2,920 × $0.152218 | $14.61 | $444.48 | $5,333.72 |
| [`azurerm_mssql_managed_instance.main`](../../terraform/sql-managed-instance.tf) | eastus2 | Capacity · General Purpose Data Stored (1 GB/Month) · 32 × $0.115 | $0.12 | $3.68 | $44.16 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_mssql_managed_instance.main` — 4 total vCores for 730 hours. Backup storage is excluded.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/sql-managed-instance.tf)
- Confirm data storage and IOPS. Replace placeholder backup redundancy before adding billable short and long term backup GB. [`azurerm_mssql_managed_instance.main`](../../terraform/sql-managed-instance.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
