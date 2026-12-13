# Cost estimate for `storage/azure-netapp-files/teamcenter/baseline`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../tests/tiers.tftest.hcl)

Measure resource log GB from the web, enterprise and database security groups. Size Teamcenter hosts, database and NetApp file storage separately from this network baseline.

## What to confirm

- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
