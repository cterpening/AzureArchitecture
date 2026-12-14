# Cost estimate for `hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/edge`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../../../catalog/cost-estimates.md)

## How to complete this estimate

Use the longest expected disconnection and event rate to size the local journal and outbox. Allocate edge cluster storage and compute, then measure relay traffic when connectivity returns.

Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.

Use the [sizing and traffic guide](../../../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.

See the [measurement guide](../../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
