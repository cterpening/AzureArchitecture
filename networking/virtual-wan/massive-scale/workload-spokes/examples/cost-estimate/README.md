# Cost estimate for `networking/virtual-wan/massive-scale/workload-spokes`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Confirm both regions and the default layout of two spokes per hub across four hubs. Measure traffic per spoke and diagnostic GB, then reconcile shared hub charges with the connectivity deployment.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_virtual_network.workload`](../../terraform/main.tf), [`azurerm_subnet.workload`](../../terraform/main.tf), [`azurerm_monitor_diagnostic_setting.spokes`](../../terraform/monitoring.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.spokes`](../../terraform/monitoring.tf)
- Supply the deployment region or resolve the referenced parent location. [`azurerm_log_analytics_workspace.spokes`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
