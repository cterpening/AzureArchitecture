# Cost estimate for `networking/virtual-wan/department-routing`

**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_virtual_network.nets`](../../terraform/main.tf), [`azurerm_subnet.nets`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit`](../../terraform/main.tf), [`azurerm_route_table.workloads`](../../terraform/main.tf), [`azurerm_subnet_route_table_association.workloads`](../../terraform/main.tf), [`azurerm_virtual_hub_connection.nets`](../../terraform/main.tf), [`azurerm_public_ip.outbound`](../../terraform/main.tf), [`azurerm_nat_gateway.outbound`](../../terraform/main.tf), [`azurerm_nat_gateway_public_ip_association.outbound`](../../terraform/main.tf), [`azurerm_subnet_nat_gateway_association.outbound`](../../terraform/main.tf), [`azurerm_network_interface.appliance`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.appliance`](../../terraform/main.tf), [`azurerm_monitor_diagnostic_setting.nic`](../../terraform/main.tf)
- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.main`](../../terraform/main.tf)
- Price virtual hub routing units and processed traffic by region. [`azurerm_virtual_hub.main`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
