# Cost estimate for `integration/azure-service-bus-geo-dr`

**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $44.52 | $1,354.15 | $16,249.80 |
| Including example usage | $44.97 | $1,367.95 | $16,415.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** The regional resource groups share a name in one subscription. Assign distinct names before deployment. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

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

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $44.52 | $1,354.15 | $16,249.80 |
| M (1×) | $44.97 | $1,367.95 | $16,415.40 |
| L (4×) | $47.70 | $1,450.75 | $17,409.00 |
| XL (10×) | $53.14 | $1,616.35 | $19,396.20 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify partitions, messaging unit scaling and replication traffic. [`azurerm_servicebus_namespace.primary`](../../terraform/azure-service-bus-geo-dr.tf), [`azurerm_servicebus_namespace.secondary`](../../terraform/azure-service-bus-geo-dr.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
