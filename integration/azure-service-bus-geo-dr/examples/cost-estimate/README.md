# Cost estimate for `integration/azure-service-bus-geo-dr`

**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $44.52 | $1,354.15 | $16,249.80 |
| Including example usage | $44.97 | $1,367.95 | $16,415.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2, westus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_servicebus_namespace.primary`](../../terraform/azure-service-bus-geo-dr.tf) | eastus2 | Capacity · Premium Messaging Unit (1/Hour) · 730 × $0.9275 | $22.26 | $677.08 | $8,124.90 |
| [`azurerm_servicebus_namespace.secondary`](../../terraform/azure-service-bus-geo-dr.tf) | westus2 | Capacity · Premium Messaging Unit (1/Hour) · 730 × $0.9275 | $22.26 | $677.08 | $8,124.90 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_servicebus_namespace.primary` — Provisioned messaging units × hours = 1 × 730.
- `azurerm_servicebus_namespace.secondary` — Provisioned messaging units × hours = 1 × 730.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Verify partitions, messaging unit scaling and replication traffic. [`azurerm_servicebus_namespace.primary`](../../terraform/azure-service-bus-geo-dr.tf), [`azurerm_servicebus_namespace.secondary`](../../terraform/azure-service-bus-geo-dr.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
