# Cost estimate for `reliability/availability-zones/sharepoint`

**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $72.19 | $2,195.84 | $26,350.08 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/placement.tftest.hcl](../../tests/placement.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_windows_virtual_machine.farm["web1"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.752 | $18.05 | $548.96 | $6,587.52 |
| [`azurerm_windows_virtual_machine.farm["web2"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.752 | $18.05 | $548.96 | $6,587.52 |
| [`azurerm_windows_virtual_machine.farm["app1"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.752 | $18.05 | $548.96 | $6,587.52 |
| [`azurerm_windows_virtual_machine.farm["app2"]`](../../main.tf) | eastus2 | Capacity · D8s v5 (1 Hour) · 730 × $0.752 | $18.05 | $548.96 | $6,587.52 |

## Quantity assumptions

- `azurerm_windows_virtual_machine.farm["web1"]` — Windows compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_windows_virtual_machine.farm["web2"]` — Windows compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_windows_virtual_machine.farm["app1"]` — Windows compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_windows_virtual_machine.farm["app2"]` — Windows compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Price Load Balancer rules and processed GB, including any outbound rules. [`azurerm_lb.web`](../../main.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_windows_virtual_machine.farm["web1"]`](../../main.tf), [`azurerm_windows_virtual_machine.farm["web2"]`](../../main.tf), [`azurerm_windows_virtual_machine.farm["app1"]`](../../main.tf), [`azurerm_windows_virtual_machine.farm["app2"]`](../../main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
