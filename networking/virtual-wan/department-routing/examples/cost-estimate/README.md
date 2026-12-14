# Cost estimate for `networking/virtual-wan/department-routing`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.00 | $182.50 | $2,190.00 |
| Including example usage | $6.45 | $196.30 | $2,355.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_virtual_hub.main`](../../terraform/main.tf) | eastus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_virtual_hub.main` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Use one Standard hub, four workload networks and two inspection networks. Size the two D2s_v5 appliances by running hours and disk size. Trace monthly GB across peering and the hub by department and add any enabled NAT or ExpressRoute capacity.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $6.00 | $182.50 | $2,190.00 |
| M (1×) | $6.45 | $196.30 | $2,355.60 |
| L (4×) | $9.18 | $279.10 | $3,349.20 |
| XL (10×) | $14.62 | $444.70 | $5,336.40 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_virtual_network.nets`](../../terraform/main.tf), [`azurerm_subnet.nets`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit`](../../terraform/main.tf), [`azurerm_route_table.workloads`](../../terraform/main.tf), [`azurerm_subnet_route_table_association.workloads`](../../terraform/main.tf), [`azurerm_virtual_hub_connection.nets`](../../terraform/main.tf), [`azurerm_public_ip.outbound`](../../terraform/main.tf), [`azurerm_nat_gateway.outbound`](../../terraform/main.tf), [`azurerm_nat_gateway_public_ip_association.outbound`](../../terraform/main.tf), [`azurerm_subnet_nat_gateway_association.outbound`](../../terraform/main.tf), [`azurerm_network_interface.appliance`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.appliance`](../../terraform/main.tf), [`azurerm_monitor_diagnostic_setting.nic`](../../terraform/main.tf)
- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.main`](../../terraform/main.tf)
- Check hub routing scale units, gateway and connection hours, appliances and monthly routed GB by path. [`azurerm_virtual_hub.main`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
