# Cost estimate for `hpc/cyclecloud-slurm`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.13 | $156.16 | $1,873.92 |
| Including example usage | $5.59 | $169.96 | $2,039.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_storage_share.slurm`](../../terraform/cyclecloud-slurm.tf) | eastus2 | Capacity · Premium LRS Provisioned (1 GB/Month) · 100 × $0.16 | $0.53 | $16.00 | $192.00 |
| [`azurerm_linux_virtual_machine.cyclecloud`](../../terraform/cyclecloud-slurm.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 730 × $0.192 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_storage_share.slurm` — Premium Files LRS provisioned v1 share at its configured quota for one month.
- `azurerm_linux_virtual_machine.cyclecloud` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $5.13 | $156.16 | $1,873.92 |
| M (1×) | $5.59 | $169.96 | $2,039.52 |
| L (4×) | $8.31 | $252.76 | $3,033.12 |
| XL (10×) | $13.75 | $418.36 | $5,020.32 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify the provisioned v1 model, snapshots, bursting and transfer. [`azurerm_storage_share.slurm`](../../terraform/cyclecloud-slurm.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine.cyclecloud`](../../terraform/cyclecloud-slurm.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
