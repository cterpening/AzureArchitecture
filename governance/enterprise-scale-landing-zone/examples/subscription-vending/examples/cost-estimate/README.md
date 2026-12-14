# Cost estimate for `governance/enterprise-scale-landing-zone/examples/subscription-vending`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

## How to complete this estimate

Inventory application resources by region and SKU and allocate shared networking, monitoring and security charges per subscription. Compare that estimate with the configured budget and its 80% alert threshold.

Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.

Use the [sizing and traffic guide](../../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check the enabled flag and instance count in the release plan. Exclude disabled instances and size each active copy. [`azurerm_subscription.new`](../../terraform/main.tf)
- Inspect the action target and count resources changed by the deployment separately from subscription tag updates. [`azapi_resource_action.tags`](../../terraform/main.tf)
- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.application`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
