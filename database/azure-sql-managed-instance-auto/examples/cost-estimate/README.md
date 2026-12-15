# Cost estimate for `database/azure-sql-managed-instance-auto`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.61 | $444.48 | $5,333.72 |
| Including example usage | $15.07 | $458.28 | $5,499.32 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** Confirm Azure Hybrid Benefit eligibility. Without it the medium example costs $750.18 per month before excess backup storage. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_mssql_managed_instance.primary`](../../terraform/azure-sql-managed-instance-auto.tf) | eastus2 | Capacity · vCore (1 Hour) · 2,920 × $0.152218 | $14.61 | $444.48 | $5,333.72 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_mssql_managed_instance.primary` — 4 total vCores for 730 hours. Each instance includes the first 32 GB of its 32 GB allocation. Backup storage is excluded.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The published four-vCore subtotal assumes Azure Hybrid Benefit under BasePrice. Verify eligible license coverage. Without it, add the license-included charge of $291.90 for 2,920 vCore-hours. The first 32 GB are included.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $14.61 | $444.48 | $5,333.72 |
| M (1×) | $15.07 | $458.28 | $5,499.32 |
| L (4×) | $17.79 | $541.08 | $6,492.92 |
| XL (10×) | $23.23 | $706.68 | $8,480.12 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm data storage and IOPS. Replace placeholder backup redundancy before adding billable short and long term backup GB. [`azurerm_mssql_managed_instance.primary`](../../terraform/azure-sql-managed-instance-auto.tf)
- BasePrice assumes Azure Hybrid Benefit. Verify eligible licenses for all vCores or add SQL licensing. [`azurerm_mssql_managed_instance.primary`](../../terraform/azure-sql-managed-instance-auto.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
