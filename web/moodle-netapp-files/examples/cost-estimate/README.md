# Cost estimate for `web/moodle-netapp-files`

**Partial · Capacity only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $28.69 | $872.67 | $10,471.99 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/moodle.tftest.hcl](../../terraform/tests/moodle.tftest.hcl)

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_netapp_pool.site`](../../terraform/main.tf) | eastus | Capacity · Standard Capacity (1 GiB/Hour) · 2,990,080 × $0.000202 | $19.86 | $604.00 | $7,247.95 |
| [`azurerm_mysql_flexible_server.site`](../../terraform/main.tf) | eastus | Capacity · vCore (1 Hour) · 1,460 × $0.0855 | $4.10 | $124.83 | $1,497.96 |
| [`azurerm_mysql_flexible_server.site`](../../terraform/main.tf) | eastus | Capacity · Storage Data Stored (1 GB/Month) · 32 × $0.115 | $0.12 | $3.68 | $44.16 |
| [`azurerm_linux_virtual_machine_scale_set.web`](../../terraform/main.tf) | eastus | Capacity · D2s v5 (1 Hour) · 1,460 × $0.096 | $4.61 | $140.16 | $1,681.92 |

## Quantity assumptions

- `azurerm_netapp_pool.site` — 4 TiB per pool for 730 hours. Volumes share the pool charge.
- `azurerm_mysql_flexible_server.site` — GP_Standard_D2ds_v4 compute. Servers × vCores per deployment = 1 × 2.
- `azurerm_mysql_flexible_server.site` — Assume 32 GiB of standard provisioned storage per server for one month. No standby configured.
- `azurerm_linux_virtual_machine_scale_set.web` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Quote NetApp backup storage, replication traffic and any cold-tier charges separately. [`azurerm_netapp_pool.site`](../../terraform/main.tf)
- Verify the storage tier and growth. Add backup overages, extra IOPS, throughput and replication traffic separately. [`azurerm_mysql_flexible_server.site`](../../terraform/main.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine_scale_set.web`](../../terraform/main.tf)
- Check the image offer and add any Linux distribution or marketplace software fees. [`azurerm_linux_virtual_machine_scale_set.web`](../../terraform/main.tf)
- Replace configured scale set capacity with observed instance-hours after scaling. [`azurerm_linux_virtual_machine_scale_set.web`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
