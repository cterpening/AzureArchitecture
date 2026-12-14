# Cost estimate for `industry/sap-on-azure/oracle-production`

**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $210.24 | $6,394.88 | $76,738.56 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/placement.tftest.hcl](../../tests/placement.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_linux_virtual_machine.host["dispatcher-1"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.host["dispatcher-2"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.host["application-1"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.host["application-2"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.host["central-1"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.host["central-2"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.host["database-1"]`](../../main.tf) | eastus2 | Capacity · E32ds v5 (1 Hour) · 730 × $2.304 | $55.30 | $1,681.92 | $20,183.04 |
| [`azurerm_linux_virtual_machine.host["database-2"]`](../../main.tf) | eastus2 | Capacity · E32ds v5 (1 Hour) · 730 × $2.304 | $55.30 | $1,681.92 | $20,183.04 |
| [`azurerm_linux_virtual_machine.host["observer-1"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.host["observer-2"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_managed_disk.oracle["1-data"]`](../../main.tf) | eastus2 | Capacity · P30 LRS Disk (1/Month) · 1 × $122.88 | $4.04 | $122.88 | $1,474.56 |
| [`azurerm_managed_disk.oracle["1-redo_a"]`](../../main.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 1 × $17.92 | $0.59 | $17.92 | $215.04 |
| [`azurerm_managed_disk.oracle["1-redo_b"]`](../../main.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 1 × $17.92 | $0.59 | $17.92 | $215.04 |
| [`azurerm_managed_disk.oracle["1-recovery"]`](../../main.tf) | eastus2 | Capacity · P40 LRS Disk (1/Month) · 1 × $235.52 | $7.74 | $235.52 | $2,826.24 |
| [`azurerm_managed_disk.oracle["2-data"]`](../../main.tf) | eastus2 | Capacity · P30 LRS Disk (1/Month) · 1 × $122.88 | $4.04 | $122.88 | $1,474.56 |
| [`azurerm_managed_disk.oracle["2-redo_a"]`](../../main.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 1 × $17.92 | $0.59 | $17.92 | $215.04 |
| [`azurerm_managed_disk.oracle["2-redo_b"]`](../../main.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 1 × $17.92 | $0.59 | $17.92 | $215.04 |
| [`azurerm_managed_disk.oracle["2-recovery"]`](../../main.tf) | eastus2 | Capacity · P40 LRS Disk (1/Month) · 1 × $235.52 | $7.74 | $235.52 | $2,826.24 |

## Quantity assumptions

- `azurerm_linux_virtual_machine.host["dispatcher-1"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["dispatcher-2"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["application-1"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["application-2"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["central-1"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["central-2"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["database-1"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["database-2"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["observer-1"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.host["observer-2"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_managed_disk.oracle["1-data"]` — Monthly managed disk count of 1 on the 1024 GiB P30 LRS tier.
- `azurerm_managed_disk.oracle["1-redo_a"]` — Monthly managed disk count of 1 on the 128 GiB P10 LRS tier.
- `azurerm_managed_disk.oracle["1-redo_b"]` — Monthly managed disk count of 1 on the 128 GiB P10 LRS tier.
- `azurerm_managed_disk.oracle["1-recovery"]` — Monthly managed disk count of 1 on the 2048 GiB P40 LRS tier.
- `azurerm_managed_disk.oracle["2-data"]` — Monthly managed disk count of 1 on the 1024 GiB P30 LRS tier.
- `azurerm_managed_disk.oracle["2-redo_a"]` — Monthly managed disk count of 1 on the 128 GiB P10 LRS tier.
- `azurerm_managed_disk.oracle["2-redo_b"]` — Monthly managed disk count of 1 on the 128 GiB P10 LRS tier.
- `azurerm_managed_disk.oracle["2-recovery"]` — Monthly managed disk count of 1 on the 2048 GiB P40 LRS tier.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Confirm VM sizes for each of the five roles in both zones and four Premium data, redo and recovery disks per database host. Add Oracle licensing and Data Guard traffic.

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine.host["dispatcher-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["dispatcher-2"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["application-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["application-2"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["central-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["central-2"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["database-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["database-2"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["observer-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["observer-2"]`](../../main.tf)
- Check the image offer and add any Linux distribution or marketplace software fees. [`azurerm_linux_virtual_machine.host["dispatcher-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["dispatcher-2"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["application-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["application-2"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["central-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["central-2"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["database-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["database-2"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["observer-1"]`](../../main.tf), [`azurerm_linux_virtual_machine.host["observer-2"]`](../../main.tf)
- Check transactions, burst fees, disk sharing, snapshots and backup separately. [`azurerm_managed_disk.oracle["1-data"]`](../../main.tf), [`azurerm_managed_disk.oracle["1-redo_a"]`](../../main.tf), [`azurerm_managed_disk.oracle["1-redo_b"]`](../../main.tf), [`azurerm_managed_disk.oracle["1-recovery"]`](../../main.tf), [`azurerm_managed_disk.oracle["2-data"]`](../../main.tf), [`azurerm_managed_disk.oracle["2-redo_a"]`](../../main.tf), [`azurerm_managed_disk.oracle["2-redo_b"]`](../../main.tf), [`azurerm_managed_disk.oracle["2-recovery"]`](../../main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
