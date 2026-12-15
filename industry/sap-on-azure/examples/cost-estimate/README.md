# Cost estimate for `industry/sap-on-azure`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $93.48 | $2,843.22 | $34,118.64 |
| Including example usage | $93.93 | $2,857.05 | $34,284.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_linux_virtual_machine.app["0"]`](../../terraform/compute-app.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.app["0"]`](../../terraform/compute-app.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 1 × $17.92 | $0.59 | $17.92 | $215.04 |
| [`azurerm_linux_virtual_machine.app["1"]`](../../terraform/compute-app.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.384 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.app["1"]`](../../terraform/compute-app.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 1 × $17.92 | $0.59 | $17.92 | $215.04 |
| [`azurerm_lb.ascs`](../../terraform/compute-ascs.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_linux_virtual_machine.ascs`](../../terraform/compute-ascs.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine.ascs`](../../terraform/compute-ascs.tf) | eastus2 | Capacity · P10 LRS Disk (1/Month) · 2 × $17.92 | $1.18 | $35.84 | $430.08 |
| [`azurerm_lb.hana`](../../terraform/compute-hana.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_linux_virtual_machine.hana`](../../terraform/compute-hana.tf) | eastus2 | Capacity · E16s v5 (1 Hour) · 1,460 × $1.008 | $48.38 | $1,471.68 | $17,660.16 |
| [`azurerm_linux_virtual_machine.hana`](../../terraform/compute-hana.tf) | eastus2 | Capacity · P15 LRS Disk (1/Month) · 2 × $34.56 | $2.27 | $69.12 | $829.44 |
| [`azurerm_managed_disk.hana_data`](../../terraform/compute-hana.tf) | eastus2 | Capacity · P20 LRS Disk (1/Month) · 2 × $66.56 | $4.38 | $133.12 | $1,597.44 |
| [`azurerm_managed_disk.hana_log`](../../terraform/compute-hana.tf) | eastus2 | Capacity · P15 LRS Disk (1/Month) · 2 × $34.56 | $2.27 | $69.12 | $829.44 |
| [`azurerm_managed_disk.hana_shared`](../../terraform/compute-hana.tf) | eastus2 | Capacity · P15 LRS Disk (1/Month) · 2 × $34.56 | $2.27 | $69.12 | $829.44 |
| [`azurerm_managed_disk.hana_backup`](../../terraform/compute-hana.tf) | eastus2 | Capacity · S30 LRS Disk (1/Month) · 2 × $40.96 | $2.69 | $81.92 | $983.04 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_linux_virtual_machine.app["0"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.app["0"]` — Monthly OS disk count of 1 on the 128 GiB P10 LRS tier.
- `azurerm_linux_virtual_machine.app["1"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.app["1"]` — Monthly OS disk count of 1 on the 128 GiB P10 LRS tier.
- `azurerm_lb.ascs` — Standard regional Load Balancer for 730 hours, including up to five rules.
- `azurerm_linux_virtual_machine.ascs` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.ascs` — Monthly OS disk count of 2 on the 128 GiB P10 LRS tier.
- `azurerm_lb.hana` — Standard regional Load Balancer for 730 hours, including up to five rules.
- `azurerm_linux_virtual_machine.hana` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.hana` — Monthly OS disk count of 2 on the 256 GiB P15 LRS tier.
- `azurerm_managed_disk.hana_data` — Monthly managed disk count of 2 on the 512 GiB P20 LRS tier.
- `azurerm_managed_disk.hana_log` — Monthly managed disk count of 2 on the 256 GiB P15 LRS tier.
- `azurerm_managed_disk.hana_shared` — Monthly managed disk count of 2 on the 256 GiB P15 LRS tier.
- `azurerm_managed_disk.hana_backup` — Monthly managed disk count of 2 on the 1024 GiB S30 LRS tier.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

All six Linux VMs use the SUSE sles-sap-15-sp5 image. The compute rates exclude SUSE software and SAP licenses. Check subscription eligibility and add any image charges for two VMs each at 4, 8 and 16 vCPUs. The two Standard load balancers include their configured rules. Add processed traffic separately.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $93.48 | $2,843.23 | $34,118.73 |
| M (1×) | $93.93 | $2,857.05 | $34,284.60 |
| L (4×) | $96.66 | $2,939.94 | $35,279.28 |
| XL (10×) | $102.11 | $3,105.72 | $37,268.64 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_role_assignment.hana_fence_peer`](../../terraform/hana-fencing.tf), [`azurerm_role_assignment.hana_fence_discovery`](../../terraform/hana-fencing.tf), [`azurerm_role_assignment.central_services_fence`](../../terraform/sap-application.tf), [`azurerm_role_assignment.central_services_discovery`](../../terraform/sap-application.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine.app["0"]`](../../terraform/compute-app.tf), [`azurerm_linux_virtual_machine.app["1"]`](../../terraform/compute-app.tf), [`azurerm_linux_virtual_machine.ascs`](../../terraform/compute-ascs.tf), [`azurerm_linux_virtual_machine.hana`](../../terraform/compute-hana.tf)
- Check the image offer and add any Linux distribution or marketplace software fees. [`azurerm_linux_virtual_machine.app["0"]`](../../terraform/compute-app.tf), [`azurerm_linux_virtual_machine.app["1"]`](../../terraform/compute-app.tf), [`azurerm_linux_virtual_machine.ascs`](../../terraform/compute-ascs.tf), [`azurerm_linux_virtual_machine.hana`](../../terraform/compute-hana.tf)
- Check transactions, burst fees, disk sharing, snapshots and backup separately. [`azurerm_linux_virtual_machine.app["0"]`](../../terraform/compute-app.tf), [`azurerm_linux_virtual_machine.app["1"]`](../../terraform/compute-app.tf), [`azurerm_linux_virtual_machine.ascs`](../../terraform/compute-ascs.tf), [`azurerm_linux_virtual_machine.hana`](../../terraform/compute-hana.tf), [`azurerm_managed_disk.hana_data`](../../terraform/compute-hana.tf), [`azurerm_managed_disk.hana_log`](../../terraform/compute-hana.tf), [`azurerm_managed_disk.hana_shared`](../../terraform/compute-hana.tf), [`azurerm_managed_disk.hana_backup`](../../terraform/compute-hana.tf)
- Match group members to the priced VM inventory and adjust only for size or capacity changes required by placement. [`azurerm_proximity_placement_group.main`](../../terraform/compute-ascs.tf)
- Check processed GB and additional load-balancing or outbound rules above five per balancer. [`azurerm_lb.ascs`](../../terraform/compute-ascs.tf), [`azurerm_lb.hana`](../../terraform/compute-hana.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
