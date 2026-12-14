# Cost estimate for `devops/azure-managed-grafana`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $3.14 | $95.40 | $1,144.79 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_dashboard_grafana.main`](../../terraform/azure-managed-grafana.tf) | eastus2 | Example · Standard User (1/Month) · 5 × $6.0 | $0.99 | $30.00 | $360.00 |
| [`azurerm_dashboard_grafana.main`](../../terraform/azure-managed-grafana.tf) | eastus2 | Example · Standard Node (1/Hour) · 1,460 × $0.034246 | $1.64 | $50.00 | $599.99 |
| [`azurerm_monitor_workspace.main`](../../terraform/azure-managed-grafana.tf) | eastus2 | Example · Metrics ingestion Metric samples (10M) · 10 × $0.16 | $0.05 | $1.60 | $19.20 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_dashboard_grafana.main` — Example. Five active users and two Standard nodes per workspace.
- `azurerm_monitor_workspace.main` — Example. 100 million ingested metric samples per workspace per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_Grafana` — `GrafanaUsers`
- `Mgmt_LogAnalytics` — `IngestedGB`
- `Mgmt_Prometheus` — `MetricSamplesIngestedMillions`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $2.05 | $62.40 | $748.79 |
| M (1×) | $3.14 | $95.40 | $1,144.79 |
| L (4×) | $8.98 | $273.00 | $3,275.99 |
| XL (10×) | $20.65 | $628.20 | $7,538.39 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify actual node count, redundancy, active users and connected data sources. [`azurerm_dashboard_grafana.main`](../../terraform/azure-managed-grafana.tf)
- Measure active time series times scrapes per month. Add query samples and rule evaluations. [`azurerm_monitor_workspace.main`](../../terraform/azure-managed-grafana.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
