# Cost estimate for `security/zero-trust-network-firewall/tic-export`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../terraform/tests/export.tftest.hcl)

Measure firewall network-rule log events and bytes per day. Check namespace throughput for the two-partition event hub and include two-day retention, export and receiver costs.

## What to confirm

- Locate the external Event Hubs namespace and reconcile capacity and ingress. [`azurerm_eventhub.pilot`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
