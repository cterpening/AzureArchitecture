# Cost estimate for `compute/aks-baseline/examples/gitops`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Compare resource requests for Flux and both staging and production overlays with spare AKS capacity. Add any extra node hours, registry transfers and log ingestion.

## What to confirm

- Verify the billing model, SKU and usage of this resource separately. [`azurerm_kubernetes_cluster_extension.flux`](../../terraform/main.tf), [`azurerm_kubernetes_flux_configuration.delivery["staging"]`](../../terraform/main.tf), [`azurerm_kubernetes_flux_configuration.delivery["production"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
