# Cost estimate for `devops/cicd-pipeline-azure-devops/examples/aks-release`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Count build and deployment minutes per release, retained registry GB and image transfers between staging and production. Check both AKS targets for temporary rollout capacity.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_role_assignment.kubelet_pull`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
