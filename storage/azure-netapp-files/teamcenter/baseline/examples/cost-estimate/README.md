# Cost estimate for `storage/azure-netapp-files/teamcenter/baseline`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/tiers.tftest.hcl](../../tests/tiers.tftest.hcl)

## How to complete this estimate

Measure resource log GB from the web, enterprise and database security groups. Size Teamcenter hosts, database and NetApp file storage separately from this network baseline.

Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.

Use the [sizing and traffic guide](../../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
