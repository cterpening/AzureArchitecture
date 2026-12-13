# Cost estimate for `compute/azure-container-apps-jobs/atlas-private-link`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Request a regional Atlas quote for the three M10 members, storage and point-in-time recovery. Add the Azure private endpoint hours and bytes processed by the mirror job.

## What to confirm

- Obtain a MongoDB Atlas quote for each cluster tier, replica and backup policy. [`mongodbatlas_advanced_cluster.database`](../../terraform/main.tf)
- Verify the billing model, SKU and usage of this resource separately. [`mongodbatlas_privatelink_endpoint.service`](../../terraform/main.tf), [`mongodbatlas_privatelink_endpoint_service.binding`](../../terraform/main.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.database`](../../terraform/main.tf)
- Supply the deployment region or resolve the referenced parent location. [`azurerm_private_endpoint.database`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
