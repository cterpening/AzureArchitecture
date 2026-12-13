# Cost estimate for `security/microsoft-defender-for-cloud/xdr`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Identify existing Defender XDR entitlements and connected sources. Measure daily billable GB by Sentinel table after exclusions and add retention and collector runtime.

## What to confirm

- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.membership`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
