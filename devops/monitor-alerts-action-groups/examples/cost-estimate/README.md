# Cost estimate for `devops/monitor-alerts-action-groups`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.05 | $1.50 | $18.00 |
| Including example usage | $0.50 | $15.30 | $183.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/alerts.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_monitor_scheduled_query_rules_alert_v2.error_logs`](../../terraform/alerts.tf) | Global | Capacity · Alerts System Log Monitored at 5 Minute Frequency (1/Month) · 1 × $1.5 | $0.05 | $1.50 | $18.00 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_monitor_scheduled_query_rules_alert_v2.error_logs` — One monthly fee per enabled five-minute log alert rule, including its first time series. The query window does not set the billing frequency.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The published subtotal includes one five-minute error log rule. Measure CPU time series, additional dimensions and action group deliveries. Apply the available notification allowance once.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.05 | $1.50 | $18.00 |
| M (1×) | $0.50 | $15.30 | $183.60 |
| L (4×) | $3.23 | $98.10 | $1,177.20 |
| XL (10×) | $8.67 | $263.70 | $3,164.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/alerts.tf)
- Count chargeable notifications by channel and destination. [`azurerm_monitor_action_group.main`](../../terraform/alerts.tf)
- Check monitored time series, evaluation frequency and notifications. [`azurerm_monitor_metric_alert.cpu_high`](../../terraform/alerts.tf)
- Check additional time series, notification channels and query data charges. [`azurerm_monitor_scheduled_query_rules_alert_v2.error_logs`](../../terraform/alerts.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
