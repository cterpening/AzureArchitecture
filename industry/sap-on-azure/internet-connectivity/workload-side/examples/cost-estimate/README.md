# Cost estimate for `industry/sap-on-azure/internet-connectivity/workload-side`

**Partial · Capacity + examples · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $18.43 | $560.64 | $6,727.68 |
| Including example usage | $18.43 | $560.66 | $6,727.92 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/audit.tfvars.json](../../terraform/tests/audit.tfvars.json) [tests/workload.tftest.hcl](../../terraform/tests/workload.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_virtual_network_peering.hub`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.hub`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_linux_virtual_machine.sap["dispatcher1"]`](../../terraform/main.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 730 × $0.192 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_linux_virtual_machine.sap["dispatcher2"]`](../../terraform/main.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 730 × $0.192 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_linux_virtual_machine.sap["router"]`](../../terraform/main.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 730 × $0.192 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_linux_virtual_machine.sap["connector"]`](../../terraform/main.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 730 × $0.192 | $4.61 | $140.16 | $1,681.92 |

## Quantity assumptions

- `azurerm_virtual_network_peering.hub` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_linux_virtual_machine.sap["dispatcher1"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.sap["dispatcher2"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.sap["router"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.sap["connector"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.

[Bulk import](inventory.csv) · [Retail rates](../../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Provide the site region and Linux VM size for two Web Dispatchers, SAProuter and Cloud Connector. Include four Premium OS disks and diagnostics. Replace the peering traffic example.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Networking_VirtualNetwork` — `EgressGB`, `IngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $18.43 | $560.65 | $6,727.74 |
| M (1×) | $18.43 | $560.66 | $6,727.92 |
| L (4×) | $18.43 | $560.72 | $6,728.64 |
| XL (10×) | $18.44 | $560.84 | $6,730.08 |

Use the [sizing and traffic guide](../../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm remote regions and price matching traffic at each remote end. [`azurerm_virtual_network_peering.hub`](../../terraform/main.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine.sap["dispatcher1"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["dispatcher2"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["router"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["connector"]`](../../terraform/main.tf)
- Check the image offer and add any Linux distribution or marketplace software fees. [`azurerm_linux_virtual_machine.sap["dispatcher1"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["dispatcher2"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["router"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["connector"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
