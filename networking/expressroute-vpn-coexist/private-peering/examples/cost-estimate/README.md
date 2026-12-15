# Cost estimate for `networking/expressroute-vpn-coexist/private-peering`

**Partial · Capacity only · Zone 1 only (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.77 | $145.00 | $1,740.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/peering.tftest.hcl](../../terraform/tests/peering.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_express_route_circuit.main`](../../terraform/main.tf) | Zone 1 | Capacity · Standard Metered Data 200 Mbps Circuit (1/Month) · 1 × $145.0 | $4.77 | $145.00 | $1,740.00 |

## Quantity assumptions

- `azurerm_express_route_circuit.main` — One full circuit-month at the test bandwidth. Zone 1 represents the equal fixed charge in all four commercial zones. The actual peering site is unknown.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The 200 Mbps Standard metered test circuit costs $145 per full month in each commercial zone. Confirm bandwidth and peering site. Price outbound GB in the actual zone, then add provider fees and the applicable share of the ExpressRoute gateway.

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm the peering site and billing zone before pricing outbound GB. Add carrier fees and any incremental gateway, monitoring and connectivity charges. [`azurerm_express_route_circuit.main`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Review any additional regions in the source. Only the listed regional, global or zone meters were priced.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
