# Cost estimate for `industry/sap-on-azure/oracle-production`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../tests/placement.tftest.hcl)

Choose a Linux VM size for each of the five roles in both zones. Add four Premium data, redo and recovery disks per database host, Oracle licensing and Data Guard traffic.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_network_interface.host`](../../main.tf), [`azurerm_linux_virtual_machine.host`](../../main.tf), [`azurerm_managed_disk.oracle`](../../main.tf), [`azurerm_virtual_machine_data_disk_attachment.oracle`](../../main.tf), [`azurerm_monitor_diagnostic_setting.host_metrics`](../../main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
