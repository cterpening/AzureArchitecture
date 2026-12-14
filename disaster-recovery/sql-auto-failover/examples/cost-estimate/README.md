# Cost estimate for `disaster-recovery/sql-auto-failover`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $12.10 | $368.19 | $4,418.25 |
| Including example usage | $12.56 | $381.99 | $4,583.85 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2, westus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_mssql_database.main`](../../terraform/sql-auto-failover.tf) | eastus2 | Capacity · vCore (1 Hour) · 1,460 × $0.152217 | $7.31 | $222.24 | $2,666.84 |
| [`azurerm_mssql_database.main`](../../terraform/sql-auto-failover.tf) | Global | Capacity · SQL license vCore (1 Hour) · 1,460 × $0.099966 | $4.80 | $145.95 | $1,751.40 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_mssql_database.main` — GP_Gen5_2 with 2 vCores for 730 hours.
- `azurerm_mssql_database.main` — LicenseIncluded adds 1,460 General Purpose SQL license vCore-hours at the Global rate alongside regional compute.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $12.10 | $368.19 | $4,418.25 |
| M (1×) | $12.56 | $381.99 | $4,583.85 |
| L (4×) | $15.28 | $464.79 | $5,577.45 |
| XL (10×) | $20.73 | $630.39 | $7,564.65 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check table-specific included retention and add chargeable retained GB-months. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check backup allowances, I/O, redundancy and read replicas. [`azurerm_mssql_database.main`](../../terraform/sql-auto-failover.tf)
- Add billable SQL storage with the applicable redundancy. [`azurerm_mssql_database.main`](../../terraform/sql-auto-failover.tf)
- Check SQL standby capacity and traffic in the partner region. [`azurerm_mssql_failover_group.main`](../../terraform/sql-auto-failover.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Review any additional regions in the source. Only the listed regional, global or zone meters were priced.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
