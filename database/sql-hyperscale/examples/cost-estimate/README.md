# Cost estimate for `database/sql-hyperscale`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.85 | $269.18 | $3,230.20 |
| Including example usage | $9.30 | $282.98 | $3,395.80 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** Verify actual allocated data size and backup usage. This estimate includes only the minimum data allocation. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_mssql_database.hyperscale`](../../terraform/sql-hyperscale.tf) | eastus2 | Capacity · vCore (1 Hour) · 1,460 × $0.18266 | $8.77 | $266.68 | $3,200.20 |
| [`azurerm_mssql_database.hyperscale`](../../terraform/sql-hyperscale.tf) | eastus2 | Capacity · Hyperscale Data Stored (1 GB/Month) · 10 × $0.25 | $0.08 | $2.50 | $30.00 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_mssql_database.hyperscale` — HS_Gen5_2 with 2 vCores for 730 hours.
- `azurerm_mssql_database.hyperscale` — Minimum of 10 GB of allocated data per new Hyperscale database. No log storage fee.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $8.85 | $269.18 | $3,230.20 |
| M (1×) | $9.30 | $282.98 | $3,395.80 |
| L (4×) | $12.03 | $365.78 | $4,389.40 |
| XL (10×) | $17.47 | $531.38 | $6,376.60 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check backup allowances, I/O, redundancy and read replicas. [`azurerm_mssql_database.hyperscale`](../../terraform/sql-hyperscale.tf)
- Replace the Hyperscale minimum with actual allocated GB as the database grows. [`azurerm_mssql_database.hyperscale`](../../terraform/sql-hyperscale.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
