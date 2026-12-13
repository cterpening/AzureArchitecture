# Cost estimate for `database/sql-database-security-module/zos-oltp`

**Blocked · No priced rows · eastus (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../terraform/tests/identity.tftest.hcl)

Replay a representative peak of terminal transfers to measure AKS CPU and memory, SQL compute and transaction log growth. Check remaining capacity on the existing cluster and database before adding resources.

## What to confirm

- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
