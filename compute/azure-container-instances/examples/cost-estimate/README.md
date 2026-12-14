# Cost estimate for `compute/azure-container-instances`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $1.59 | $48.24 | $578.85 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_group.main`](../../terraform/azure-container-instances.tf) | eastus2 | Example · Standard vCPU Duration (1 Hour) · 730 × $0.0405 | $0.97 | $29.57 | $354.78 |
| [`azurerm_container_group.main`](../../terraform/azure-container-instances.tf) | eastus2 | Example · Standard Memory Duration (1 GB Hour) · 1,095 × $0.00445 | $0.16 | $4.87 | $58.47 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_container_group.main` — Example runtime of 730 total group-hours. Assume rounded requests of 1 vCPU and 1.5 GB per group.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $1.13 | $34.44 | $413.25 |
| M (1×) | $1.59 | $48.24 | $578.85 |
| L (4×) | $4.31 | $131.04 | $1,572.45 |
| XL (10×) | $9.75 | $296.64 | $3,559.65 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check storage and transfer. Use actual group runtime including startup and retries. [`azurerm_container_group.main`](../../terraform/azure-container-instances.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
