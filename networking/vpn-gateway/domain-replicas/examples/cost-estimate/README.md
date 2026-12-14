# Cost estimate for `networking/vpn-gateway/domain-replicas`

**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $9.63 | $293.04 | $3,516.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/domain.tftest.hcl](../../terraform/tests/domain.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_windows_virtual_machine.dc["azdc1"]`](../../terraform/main.tf) | eastus2 | Capacity · D2s v5 (1 Hour) · 730 × $0.188 | $4.51 | $137.24 | $1,646.88 |
| [`azurerm_windows_virtual_machine.dc["azdc2"]`](../../terraform/main.tf) | eastus2 | Capacity · D2s v5 (1 Hour) · 730 × $0.188 | $4.51 | $137.24 | $1,646.88 |
| [`azurerm_managed_disk.directory["azdc1"]`](../../terraform/main.tf) | eastus2 | Capacity · P6 LRS Disk (1/Month) · 1 × $9.2801 | $0.31 | $9.28 | $111.36 |
| [`azurerm_managed_disk.directory["azdc2"]`](../../terraform/main.tf) | eastus2 | Capacity · P6 LRS Disk (1/Month) · 1 × $9.2801 | $0.31 | $9.28 | $111.36 |

## Quantity assumptions

- `azurerm_windows_virtual_machine.dc["azdc1"]` — Windows compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_windows_virtual_machine.dc["azdc2"]` — Windows compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_managed_disk.directory["azdc1"]` — Monthly managed disk count of 1 on the 64 GiB P6 LRS tier.
- `azurerm_managed_disk.directory["azdc2"]` — Monthly managed disk count of 1 on the 64 GiB P6 LRS tier.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Confirm two Standard_D2s_v5 Windows Server hosts and one 64 GiB directory disk each. Add Premium OS disks, replication traffic over the existing private connection and VM monitoring.

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_windows_virtual_machine.dc["azdc1"]`](../../terraform/main.tf), [`azurerm_windows_virtual_machine.dc["azdc2"]`](../../terraform/main.tf)
- Check transactions, burst fees, disk sharing, snapshots and backup separately. [`azurerm_managed_disk.directory["azdc1"]`](../../terraform/main.tf), [`azurerm_managed_disk.directory["azdc2"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
