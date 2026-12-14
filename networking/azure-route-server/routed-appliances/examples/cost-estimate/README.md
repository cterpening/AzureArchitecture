# Cost estimate for `networking/azure-route-server/routed-appliances`

**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.85 | $147.46 | $1,769.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [../region.example.json](../../region.example.json) [tests/edge.tftest.hcl](../../terraform/tests/edge.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.underlay["primary"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_public_ip.underlay["standby"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_linux_virtual_machine.edge["primary"]`](../../terraform/main.tf) | eastus2 | Capacity · D2s v5 (1 Hour) · 730 × $0.096 | $2.30 | $70.08 | $840.96 |
| [`azurerm_linux_virtual_machine.edge["standby"]`](../../terraform/main.tf) | eastus2 | Capacity · D2s v5 (1 Hour) · 730 × $0.096 | $2.30 | $70.08 | $840.96 |

## Quantity assumptions

- `azurerm_public_ip.underlay["primary"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.underlay["standby"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_linux_virtual_machine.edge["primary"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.edge["standby"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Verify the test region and size for both Linux appliances. Check whether existing IPs replace the two new addresses. Add Premium OS disks, tunnel egress and diagnostics, and allocate the shared Route Server cost once.

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_role_assignment.tunnel`](../../terraform/main.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.underlay["primary"]`](../../terraform/main.tf), [`azurerm_public_ip.underlay["standby"]`](../../terraform/main.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine.edge["primary"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.edge["standby"]`](../../terraform/main.tf)
- Check the image offer and add any Linux distribution or marketplace software fees. [`azurerm_linux_virtual_machine.edge["primary"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.edge["standby"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
