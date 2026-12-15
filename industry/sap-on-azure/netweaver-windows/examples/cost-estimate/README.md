# Cost estimate for `industry/sap-on-azure/netweaver-windows`

**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.75 | $205.46 | $2,465.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/site.json](../../terraform/tests/site.json) [tests/windows.tftest.hcl](../../terraform/tests/windows.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_lb.tier["central"]`](../../terraform/main.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_lb.tier["sql"]`](../../terraform/main.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_managed_disk.sql["sql1-data"]`](../../terraform/main.tf) | eastus2 | Capacity · P20 LRS Disk (1/Month) · 1 × $66.56 | $2.19 | $66.56 | $798.72 |
| [`azurerm_managed_disk.sql["sql1-log"]`](../../terraform/main.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 1 × $17.92 | $0.59 | $17.92 | $215.04 |
| [`azurerm_managed_disk.sql["sql2-data"]`](../../terraform/main.tf) | eastus2 | Capacity · P20 LRS Disk (1/Month) · 1 × $66.56 | $2.19 | $66.56 | $798.72 |
| [`azurerm_managed_disk.sql["sql2-log"]`](../../terraform/main.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 1 × $17.92 | $0.59 | $17.92 | $215.04 |

## Quantity assumptions

- `azurerm_lb.tier["central"]` — Standard regional Load Balancer for 730 hours, including up to five rules.
- `azurerm_lb.tier["sql"]` — Standard regional Load Balancer for 730 hours, including up to five rules.
- `azurerm_managed_disk.sql["sql1-data"]` — Monthly managed disk count of 1 on the 512 GiB P20 LRS tier.
- `azurerm_managed_disk.sql["sql1-log"]` — Monthly managed disk count of 1 on the 128 GiB P10 LRS tier.
- `azurerm_managed_disk.sql["sql2-data"]` — Monthly managed disk count of 1 on the 512 GiB P20 LRS tier.
- `azurerm_managed_disk.sql["sql2-log"]` — Monthly managed disk count of 1 on the 128 GiB P10 LRS tier.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Choose Windows VM sizes for the central services, application and SQL pairs across two zones. Add SQL Server licensing and six OS disks. The two Standard internal load balancers include the central services and SQL listener rules. Add processed GB and check the four priced data and log disks against the database layout.

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_network_interface_backend_address_pool_association.cluster`](../../terraform/main.tf)
- Check processed GB and additional load-balancing or outbound rules above five per balancer. [`azurerm_lb.tier["central"]`](../../terraform/main.tf), [`azurerm_lb.tier["sql"]`](../../terraform/main.tf)
- Confirm Windows Server PAYG eligibility. Check desktop or custom image licensing. [`azurerm_windows_virtual_machine.host["central1"]`](../../terraform/main.tf), [`azurerm_windows_virtual_machine.host["central2"]`](../../terraform/main.tf), [`azurerm_windows_virtual_machine.host["app1"]`](../../terraform/main.tf), [`azurerm_windows_virtual_machine.host["app2"]`](../../terraform/main.tf), [`azurerm_windows_virtual_machine.host["sql1"]`](../../terraform/main.tf), [`azurerm_windows_virtual_machine.host["sql2"]`](../../terraform/main.tf)
- Check transactions, burst fees, disk sharing, snapshots and backup separately. [`azurerm_managed_disk.sql["sql1-data"]`](../../terraform/main.tf), [`azurerm_managed_disk.sql["sql1-log"]`](../../terraform/main.tf), [`azurerm_managed_disk.sql["sql2-data"]`](../../terraform/main.tf), [`azurerm_managed_disk.sql["sql2-log"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
