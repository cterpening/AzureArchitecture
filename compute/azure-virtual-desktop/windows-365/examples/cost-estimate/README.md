# Cost estimate for `compute/azure-virtual-desktop/windows-365`

**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.20 | $36.50 | $438.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/network.tftest.hcl](../../tests/network.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.egress`](../../network.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_nat_gateway.egress`](../../network.tf) | Global | Capacity · Standard Gateway (1 Hour) · 730 × $0.045 | $1.08 | $32.85 | $394.20 |

## Quantity assumptions

- `azurerm_public_ip.egress` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_nat_gateway.egress` — Assume 730 total provisioned hours. Standard NAT Gateway at the Global rate, charged once per gateway.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_role_assignment.windows_365`](../../network.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.egress`](../../network.tf)
- Measure outbound and return GB processed. Check bandwidth and public IP costs separately, counting each address only once. [`azurerm_nat_gateway.egress`](../../network.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
