# Cost estimate for `database/sql-managed-instance/ims-rehost`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

## How to complete this estimate

Measure IMS data volume, log growth and peak CPU during a representative batch. Check available SQL Managed Instance capacity, backup retention and Raincode runtime licensing.

Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
