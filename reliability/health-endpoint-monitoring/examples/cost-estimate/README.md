# Cost estimate for `reliability/health-endpoint-monitoring`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $2.71 | $82.49 | $989.88 |
| Including example usage | $3.17 | $96.29 | $1,155.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_service_plan.main`](../../terraform/app-service.tf) | eastus2 | Capacity · S1 App (1 Hour) · 730 × $0.095 | $2.28 | $69.35 | $832.20 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_application_insights_standard_web_test.health`](../../terraform/monitoring.tf) | eastus2 | Capacity · Standard Web Test Execution (1) · 26,280 × $0.0005 | $0.43 | $13.14 | $157.68 |

## Quantity assumptions

- `azurerm_service_plan.main` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_application_insights_standard_web_test.health` — Assume enabled checks every 300 seconds in 3 locations.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $2.71 | $82.49 | $989.88 |
| M (1×) | $3.17 | $96.29 | $1,155.48 |
| L (4×) | $5.89 | $179.09 | $2,149.08 |
| XL (10×) | $11.33 | $344.69 | $4,136.28 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.main`](../../terraform/app-service.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify actual probe frequency, retries and test locations. [`azurerm_application_insights_standard_web_test.health`](../../terraform/monitoring.tf)
- Check monitored time series, evaluation frequency and notifications. [`azurerm_monitor_metric_alert.availability`](../../terraform/monitoring.tf)
- Count chargeable notifications by channel and destination. [`azurerm_monitor_action_group.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
