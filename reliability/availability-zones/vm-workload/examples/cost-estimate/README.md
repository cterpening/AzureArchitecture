# Cost estimate for `reliability/availability-zones/vm-workload`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Read VM sizes and hourly instance counts for both scale sets from the deployment profile. Add the WAF v2 gateway, internal load balancer, Premium ZRS journal disks per API instance and log ingestion.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.workload`](../../terraform/main.tf)
- Supply the deployment region or resolve the referenced parent location. [`azurerm_log_analytics_workspace.workload`](../../terraform/main.tf)
- Expand embedded ARM resources, service tiers and any dependent deployments. [`azurerm_resource_group_template_deployment.tiers`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
