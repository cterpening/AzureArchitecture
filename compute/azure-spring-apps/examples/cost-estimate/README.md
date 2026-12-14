# Cost estimate for `compute/azure-spring-apps`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.62 | $170.82 | $2,049.84 |
| Including example usage | $6.07 | $184.62 | $2,215.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** Use for an existing eligible subscription only. Basic and Standard plans no longer accept new customers. Reprice a migration separately. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_spring_cloud_service.main`](../../terraform/azure-spring-apps.tf) | eastus2 | Capacity · Basic vCPU and Memory Group Duration (1 Hour) · 730 × $0.234 | $5.62 | $170.82 | $2,049.84 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_spring_cloud_service.main` — One Basic base group per running service for 730 hours. Assumes an eligible existing customer and no remaining shared monthly grant.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The Basic group includes two vCPUs and 4 GB per running service. The B0 app has no deployment profile. Obtain replica counts and quotas to check overage. Only existing customers are eligible. Plan migration before March 31, 2028.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $5.62 | $170.82 | $2,049.84 |
| M (1×) | $6.07 | $184.62 | $2,215.44 |
| L (4×) | $8.79 | $267.42 | $3,209.04 |
| XL (10×) | $14.24 | $433.02 | $5,196.24 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm eligible Spring service hours and remaining monthly grant. Add only compute and memory above the included group, plus network traffic. [`azurerm_spring_cloud_service.main`](../../terraform/azure-spring-apps.tf)
- List running deployments per app and consolidate replica usage under the shared Spring service plan. [`azurerm_spring_cloud_app.main`](../../terraform/azure-spring-apps.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
