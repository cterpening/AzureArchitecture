# Cost estimate for `industry/sap-on-azure/internet-connectivity`

**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.67 | $476.69 | $5,720.28 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/audit.tfvars.json](../../terraform/tests/audit.tfvars.json) [tests/edge.tftest.hcl](../../terraform/tests/edge.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.gateway`](../../terraform/gateway.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_application_gateway.sap`](../../terraform/gateway.tf) | eastus2 | Capacity · Standard Fixed Cost (1/Hour) · 730 × $0.36 | $8.64 | $262.80 | $3,153.60 |
| [`azurerm_application_gateway.sap`](../../terraform/gateway.tf) | eastus2 | Capacity · Standard Capacity Units (1/Hour) · 14,600 × $0.0144 | $6.91 | $210.24 | $2,522.88 |

## Quantity assumptions

- `azurerm_public_ip.gateway` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_application_gateway.sap` — Assume 730 total provisioned hours. WAF v2 fixed fee at the regular rate without discounts.
- `azurerm_application_gateway.sap` — Gateway count × reserved instances × capacity units per instance × hours = 1 × 2 × 10 × 730 = 14,600 capacity-unit hours.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Select the hub region and measure WAF v2 capacity as the gateway scales from two to eight instances. Check the public IP allocation, then add firewall traffic, hub peering and logs.

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm both VNet regions and price ingress and egress at each peering end. [`azurerm_virtual_network_peering.perimeter`](../../terraform/firewall.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.gateway`](../../terraform/gateway.tf)
- Check WAF policy, rule and request charges by gateway SKU. [`azurerm_web_application_firewall_policy.sap`](../../terraform/gateway.tf)
- Add hourly capacity above the reserved minimum, CAPTCHA sessions and bandwidth. [`azurerm_application_gateway.sap`](../../terraform/gateway.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
