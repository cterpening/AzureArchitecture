# Cost estimate for `compute/azure-container-apps-jobs/raincode-compiler`

**Blocked · No priced rows · eastus (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../terraform/tests/job.tftest.hcl)

Multiply monthly compiler runs by measured seconds at 1 vCPU and 2 GiB per replica. Use the Container Apps environment plan and confirm Raincode licensing separately.

## What to confirm

- Check Container Apps plan, active and idle CPU and memory, requests and environment. [`azurerm_container_app_job.compiler`](../../terraform/job.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
