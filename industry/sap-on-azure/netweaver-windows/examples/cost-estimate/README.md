# Cost estimate for `industry/sap-on-azure/netweaver-windows`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Choose Windows VM sizes for the central services, application and SQL pairs across two zones. Include SQL Server licensing, six OS disks, data and log disks for both database hosts and the internal load balancers.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_network_interface.host`](../../terraform/main.tf), [`azurerm_network_interface_backend_address_pool_association.cluster`](../../terraform/main.tf), [`azurerm_windows_virtual_machine.host`](../../terraform/main.tf), [`azurerm_managed_disk.sql`](../../terraform/main.tf), [`azurerm_virtual_machine_data_disk_attachment.sql`](../../terraform/main.tf)
- Price Load Balancer rules and processed GB, including any outbound rules. [`azurerm_lb.tier["central"]`](../../terraform/main.tf), [`azurerm_lb.tier["sql"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
