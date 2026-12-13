# Cost estimate for `networking/azure-route-server/routed-appliances`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Supply the region and size for both Linux appliances. Add Premium OS disks, public IPv4 hours, tunnel egress and diagnostics, and allocate the shared Route Server cost once.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_user_assigned_identity.edge`](../../terraform/main.tf), [`azurerm_role_assignment.tunnel`](../../terraform/main.tf), [`azurerm_public_ip.underlay`](../../terraform/main.tf), [`azurerm_network_security_group.edge`](../../terraform/main.tf), [`azurerm_network_interface.edge`](../../terraform/main.tf), [`azurerm_network_interface_security_group_association.edge`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.edge`](../../terraform/main.tf), [`azurerm_route_server_bgp_connection.edge`](../../terraform/main.tf), [`azurerm_monitor_diagnostic_setting.edge`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
