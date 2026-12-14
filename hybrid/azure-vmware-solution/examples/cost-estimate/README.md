# Cost estimate for `hybrid/azure-vmware-solution`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $529.10 | $16,093.46 | $193,121.47 |
| Including example usage | $529.55 | $16,107.26 | $193,287.07 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_vmware_private_cloud.main`](../../terraform/azure-vmware-solution.tf) | eastus2 | Capacity · AV36 VCF BYOL Node (1 Hour) · 2,190 × $7.34861 | $529.10 | $16,093.46 | $193,121.47 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_vmware_private_cloud.main` — 3 AV36 management cluster hosts per private cloud at 730 hours each. The PAYG rate requires portable VMware Cloud Foundation licenses.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Three AV36 management hosts are priced for 730 hours each. Confirm the portable VCF license cost separately. Add connectivity, additional hosts and transfer. Verify availability and the AV36 migration plan.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $529.10 | $16,093.46 | $193,121.47 |
| M (1×) | $529.55 | $16,107.26 | $193,287.07 |
| L (4×) | $532.28 | $16,190.06 | $194,280.67 |
| XL (10×) | $537.72 | $16,355.66 | $196,267.87 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add separately purchased VCF licenses, additional hosts and connectivity. Confirm host availability and migration timing before AV36 retirement. [`azurerm_vmware_private_cloud.main`](../../terraform/azure-vmware-solution.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
