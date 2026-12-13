# Cost estimate for `industry/sap-on-azure/internet-connectivity/workload-side`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Provide the site region and Linux VM size for two Web Dispatchers, SAProuter and Cloud Connector. Include four Premium OS disks, workload-side peering traffic and diagnostics.

## What to confirm

- Confirm both VNet regions and price ingress and egress at each peering end. [`azurerm_virtual_network_peering.hub`](../../terraform/main.tf)
- Supply the exact ARM VM size for each pool or instance. [`azurerm_linux_virtual_machine.sap["dispatcher1"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["dispatcher2"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["router"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["connector"]`](../../terraform/main.tf)
- Check the image offer and add any Linux distribution or marketplace software fees. [`azurerm_linux_virtual_machine.sap["dispatcher1"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["dispatcher2"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["router"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.sap["connector"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
