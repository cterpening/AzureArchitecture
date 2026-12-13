# Cost estimate for `networking/vpn-gateway/domain-replicas`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../terraform/tests/domain.tftest.hcl)

Price two Standard_D2s_v5 Windows Server hosts with Premium OS disks and one 64 GiB directory disk each. Add replication traffic over the existing private connection and VM monitoring.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_network_interface.dc`](../../terraform/main.tf), [`azurerm_windows_virtual_machine.dc`](../../terraform/main.tf), [`azurerm_managed_disk.directory`](../../terraform/main.tf), [`azurerm_virtual_machine_data_disk_attachment.directory`](../../terraform/main.tf), [`azurerm_monitor_diagnostic_setting.dc`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
