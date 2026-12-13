# Cost estimate for `compute/azure-virtual-desktop/azure-local`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../tests/infra.tftest.hcl)

Count named users and peak concurrent RemoteApp sessions. Allocate the Azure Local Windows host, user entitlements, FSLogix share capacity and broker log ingestion.

## What to confirm

- Add session host VM hours, user licensing and profile storage. [`azurerm_virtual_desktop_host_pool.local`](../../main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
