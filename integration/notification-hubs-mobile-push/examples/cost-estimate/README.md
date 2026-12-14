# Cost estimate for `integration/notification-hubs-mobile-push`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.90 | $209.81 | $2,517.74 |
| Including example usage | $7.35 | $223.61 | $2,683.34 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_notification_hub_namespace.main`](../../terraform/notification-hubs-mobile-push.tf) | eastus2 | Capacity · Standard Unit (1/Month) · 1 × $200.0 | $6.58 | $200.00 | $2,400.00 |
| [`azurerm_servicebus_namespace.main`](../../terraform/notification-hubs-mobile-push.tf) | eastus2 | Capacity · Standard Base Unit (1/Hour) · 730 × $0.013441 | $0.32 | $9.81 | $117.74 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_notification_hub_namespace.main` — One monthly unit per namespace.
- `azurerm_servicebus_namespace.main` — One Standard subscription base charge over 730 hours.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $6.90 | $209.81 | $2,517.74 |
| M (1×) | $7.35 | $223.61 | $2,683.34 |
| L (4×) | $10.07 | $306.41 | $3,676.94 |
| XL (10×) | $15.52 | $472.01 | $5,664.14 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check subscription sharing, push overages and private connectivity. [`azurerm_notification_hub_namespace.main`](../../terraform/notification-hubs-mobile-push.tf)
- Check existing subscription base charges, brokered connections and messaging operations. [`azurerm_servicebus_namespace.main`](../../terraform/notification-hubs-mobile-push.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
