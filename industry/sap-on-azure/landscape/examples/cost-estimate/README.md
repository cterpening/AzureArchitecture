# Cost estimate for `industry/sap-on-azure/landscape`

**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $39.62 | $1,205.00 | $14,460.03 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/landscape.tftest.hcl](../../terraform/tests/landscape.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_netapp_pool.site`](../../terraform/main.tf) | eastus2 | Capacity · Premium Capacity (1 GiB/Hour) · 2,990,080 × $0.000403 | $39.62 | $1,205.00 | $14,460.03 |

## Quantity assumptions

- `azurerm_netapp_pool.site` — 4 TiB per pool for 730 hours. Volumes share the pool charge.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Identify recovery sites within the six SAP environments. Size compute for each and add hub transit, peering traffic and replicated changes. Verify how many 4 TiB Premium NetApp pools are needed beyond the priced allocation.

Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check the enabled flag and instance count in the release plan. Exclude disabled instances and size each active copy. [`azurerm_virtual_network_peering.recovery`](../../terraform/main.tf)
- Confirm both VNet regions and price ingress and egress at each peering end. [`azapi_resource.hub`](../../terraform/main.tf), [`azurerm_virtual_network_peering.spoke`](../../terraform/main.tf)
- Quote NetApp backup storage, replication traffic and any cold-tier charges separately. [`azurerm_netapp_pool.site`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
