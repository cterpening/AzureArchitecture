# Cost estimate for `security/defender-for-cloud/workload-benchmark`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Inventory the target Linux VMs and storage accounts covered by the seven checks. Confirm enabled Defender plans, protected resource counts and billable scans in the parent subscription.

## What to confirm

- Provide the instance map and locations for for_each. [`azapi_resource.benchmark`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
