# Cost estimate for `compute/container-apps-dapr`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.49 | $14.88 | $178.55 |
| Including example usage | $0.94 | $28.68 | $344.15 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_servicebus_namespace.sb`](../../terraform/container-apps-dapr.tf) | eastus2 | Capacity · Standard Base Unit (1/Hour) · 730 × $0.013441 | $0.32 | $9.81 | $117.74 |
| [`azurerm_container_registry.acr`](../../terraform/container-apps-dapr.tf) | eastus2 | Capacity · Basic Registry Unit (1/Day) · 30.416667 × $0.1666 | $0.17 | $5.07 | $60.81 |
| [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_servicebus_namespace.sb` — One Standard subscription base charge over 730 hours.
- `azurerm_container_registry.acr` — Registry count of 1 for a full month in the primary region.
- `azurerm_log_analytics_workspace.law` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.49 | $14.88 | $178.55 |
| M (1×) | $0.94 | $28.68 | $344.15 |
| L (4×) | $3.67 | $111.48 | $1,337.75 |
| XL (10×) | $9.11 | $277.08 | $3,324.95 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check Container Apps plan, active and idle CPU and memory, requests and environment. [`azurerm_container_app_environment.env`](../../terraform/container-apps-dapr.tf), [`azurerm_container_app.order_processor`](../../terraform/container-apps-dapr.tf), [`azurerm_container_app.order_publisher`](../../terraform/container-apps-dapr.tf)
- Check existing subscription base charges, brokered connections and messaging operations. [`azurerm_servicebus_namespace.sb`](../../terraform/container-apps-dapr.tf)
- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.acr`](../../terraform/container-apps-dapr.tf)
- Count Dapr publishes, deliveries and retries against the backing Service Bus namespace and include its base charge only once. [`azurerm_container_app_environment_dapr_component.pubsub`](../../terraform/container-apps-dapr.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
