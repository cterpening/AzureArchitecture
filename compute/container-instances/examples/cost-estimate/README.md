# Cost estimate for `compute/container-instances`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.67 | $20.28 | $243.31 |
| Including example usage | $2.25 | $68.56 | $822.67 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_registry.main`](../../terraform/container-instances.tf) | eastus2 | Capacity · Standard Registry Unit (1/Day) · 30.416667 × $0.6666 | $0.67 | $20.28 | $243.31 |
| [`azurerm_container_group.web`](../../terraform/container-instances.tf) | eastus2 | Example · Standard vCPU Duration (1 Hour) · 730 × $0.0405 | $0.97 | $29.57 | $354.78 |
| [`azurerm_container_group.web`](../../terraform/container-instances.tf) | eastus2 | Example · Standard Memory Duration (1 GB Hour) · 1,095 × $0.00445 | $0.16 | $4.87 | $58.47 |
| [`azurerm_container_group.init`](../../terraform/container-instances.tf) | eastus2 | Example · Standard vCPU Duration (1 Hour) · 1 × $0.0405 | $0.001332 | $0.04 | $0.49 |
| [`azurerm_container_group.init`](../../terraform/container-instances.tf) | eastus2 | Example · Standard Memory Duration (1 GB Hour) · 0.5 × $0.00445 | $0.000073 | $0.002225 | $0.03 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_container_registry.main` — Registry count of 1 for a full month in the primary region.
- `azurerm_container_group.web` — Example runtime of 730 total group-hours. Assume rounded requests of 1 vCPU and 1.5 GB per group.
- `azurerm_container_group.init` — Example runtime of 1 total group-hours. Assume rounded requests of 1 vCPU and 0.5 GB per group.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Containers_ACI` — `MemoryGBHours`, `VcpuHours`
- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $1.80 | $54.72 | $656.69 |
| M (1×) | $2.25 | $68.56 | $822.67 |
| L (4×) | $4.98 | $151.48 | $1,817.81 |
| XL (10×) | $10.43 | $317.34 | $3,808.09 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.main`](../../terraform/container-instances.tf)
- Check storage and transfer. Use actual group runtime including startup and retries. [`azurerm_container_group.web`](../../terraform/container-instances.tf), [`azurerm_container_group.init`](../../terraform/container-instances.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
