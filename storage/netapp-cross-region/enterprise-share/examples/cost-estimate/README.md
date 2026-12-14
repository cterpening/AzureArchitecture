# Cost estimate for `storage/netapp-cross-region/enterprise-share`

**Blocked · No priced rows · eastus, westus2**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus, westus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## How to complete this estimate

Check spare Premium pool capacity in both regions against the default 100 GiB volume quota per site. Estimate initial replication and changed GB at the selected interval, then add any required pool expansion.

Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify the existing NetApp capacity pool and incremental throughput costs. [`azurerm_netapp_volume.primary`](../../terraform/main.tf), [`azurerm_netapp_volume.secondary`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
