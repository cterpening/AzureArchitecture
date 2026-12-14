# Cost estimate for `compute/aks-baseline/examples/gitops`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

## How to complete this estimate

Compare resource requests for Flux and both staging and production overlays with spare AKS capacity. Add any extra node hours, registry transfers and log ingestion.

Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.

Use the [sizing and traffic guide](../../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Compare extension CPU and memory requests with spare node capacity and include only additional node-hours and paid features. [`azurerm_kubernetes_cluster_extension.flux`](../../terraform/main.tf)
- Inspect the manifests at the configured revision and size workloads by replica count, resource requests and persistent volume GiB. [`azurerm_kubernetes_flux_configuration.delivery["staging"]`](../../terraform/main.tf), [`azurerm_kubernetes_flux_configuration.delivery["production"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
