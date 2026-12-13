# Cost estimate for `compute/azure-virtual-desktop/bcdr`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Size active and warm standby session hosts in both regions. Include two 100 GiB Premium Files shares, private endpoints and cross-region FSLogix writes, plus recovery test hours.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_virtual_desktop_host_pool.regional`](../../main.tf), [`azurerm_virtual_desktop_application_group.regional`](../../main.tf), [`azurerm_virtual_desktop_workspace.regional`](../../main.tf), [`azurerm_virtual_desktop_workspace_application_group_association.regional`](../../main.tf), [`azurerm_storage_account.profile`](../../main.tf), [`azurerm_storage_share.profiles`](../../main.tf), [`azurerm_role_assignment.profiles`](../../main.tf), [`azurerm_private_endpoint.profiles`](../../main.tf), [`azurerm_user_assigned_identity.observer`](../../operations.tf), [`azurerm_role_assignment.observe_pool`](../../operations.tf), [`azurerm_monitor_diagnostic_setting.broker`](../../operations.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
