# Cost estimate for `database/sql-managed-instance/hsm-tde`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

For a full release, price one zone-redundant Business Critical Gen5 instance in each region with 8 vCores and 256 GB of storage each. Include the multi-region Managed HSM pool, private endpoints, backups and replication.

## What to confirm

- Provide the instance map and locations for for_each. [`azapi_resource.key`](../../terraform/main.tf), [`azapi_resource.protector`](../../terraform/main.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.hsm["primary"]`](../../terraform/main.tf), [`azurerm_private_endpoint.hsm["secondary"]`](../../terraform/main.tf)
- Supply the deployment region or resolve the referenced parent location. [`azurerm_private_endpoint.hsm["primary"]`](../../terraform/main.tf), [`azurerm_private_endpoint.hsm["secondary"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
