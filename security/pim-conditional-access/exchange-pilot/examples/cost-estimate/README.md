# Cost estimate for `security/pim-conditional-access/exchange-pilot`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Count distinct pilot users across the four access policies. Compare required Entra and Exchange entitlements with assigned licenses and include any additional sign-in log retention.

## What to confirm

- Provide the instance map and locations for for_each. [`azuread_conditional_access_policy.exchange`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
