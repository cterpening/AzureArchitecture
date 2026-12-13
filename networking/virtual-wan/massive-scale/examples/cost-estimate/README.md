# Cost estimate for `networking/virtual-wan/massive-scale`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Specify both regions and size four hubs with four ExpressRoute gateways and eight Standard_D4s_v5 inspection VMs. Include eight provider circuits, NAT gateways, load balancers, disks and traffic through each hub.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_public_ip.nat`](../../terraform/inspection.tf), [`azurerm_nat_gateway.security`](../../terraform/inspection.tf), [`azurerm_nat_gateway_public_ip_association.security`](../../terraform/inspection.tf), [`azurerm_virtual_network.security`](../../terraform/inspection.tf), [`azurerm_subnet.inspection`](../../terraform/inspection.tf), [`azurerm_subnet_nat_gateway_association.inspection`](../../terraform/inspection.tf), [`azurerm_route_table.egress`](../../terraform/inspection.tf), [`azurerm_subnet_route_table_association.inspection`](../../terraform/inspection.tf), [`azurerm_network_security_group.inspection`](../../terraform/inspection.tf), [`azurerm_lb.inspection`](../../terraform/inspection.tf), [`azurerm_lb_backend_address_pool.nodes`](../../terraform/inspection.tf), [`azurerm_lb_probe.ready`](../../terraform/inspection.tf), [`azurerm_lb_rule.ha`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection`](../../terraform/inspection.tf), [`azurerm_monitor_diagnostic_setting.inspection`](../../terraform/inspection.tf), [`azurerm_virtual_hub.hubs`](../../terraform/main.tf), [`azurerm_express_route_gateway.hubs`](../../terraform/main.tf), [`azurerm_virtual_hub_route_table.workload`](../../terraform/main.tf), [`azurerm_virtual_hub_route_table.security`](../../terraform/main.tf), [`azurerm_virtual_hub_connection.security`](../../terraform/main.tf), [`azurerm_virtual_hub_route_table_route.from_office`](../../terraform/main.tf), [`azurerm_virtual_hub_route_table_route.from_workload`](../../terraform/main.tf), [`azurerm_express_route_connection.circuits`](../../terraform/main.tf), [`azurerm_virtual_hub_connection.workload`](../../terraform/main.tf)
- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.wan`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.network`](../../terraform/main.tf)
- Supply the deployment region or resolve the referenced parent location. [`azurerm_log_analytics_workspace.network`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
