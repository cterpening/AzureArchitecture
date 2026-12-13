# Cost estimate for `ai-ml/basic-foundry-chat/landing-zone`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Identify the Linux App Service plan and any additional workers needed for chat. Measure monthly agent calls and tokens by model, then add private endpoint hours, processed traffic and diagnostic logs.

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_private_endpoint.workload`](../../terraform/main.tf)
- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.application`](../../terraform/main.tf), [`azapi_resource.version`](../../terraform/main.tf)
- Verify the billing model, SKU and usage of this resource separately. [`azurerm_linux_web_app.chat`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
