# Cost estimate for `governance/enterprise-scale-landing-zone/examples/subscription-vending`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Inventory application resources by region and SKU and allocate shared networking, monitoring and security charges per subscription. Compare that estimate with the configured budget and its 80% alert threshold.

## What to confirm

- Resolve the conditional count before including this resource. [`azurerm_subscription.new`](../../terraform/main.tf)
- Verify the billing model, SKU and usage of this resource separately. [`azapi_resource_action.tags`](../../terraform/main.tf)
- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.application`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
