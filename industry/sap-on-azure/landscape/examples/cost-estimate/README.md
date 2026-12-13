# Cost estimate for `industry/sap-on-azure/landscape`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Identify recovery sites within the six SAP environments. Size compute for each and add hub transit, peering traffic, 4 TiB Premium NetApp pools and replicated changes where configured.

## What to confirm

- Resolve the conditional count before including this resource. [`azurerm_virtual_network_peering.recovery`](../../terraform/main.tf)
- Confirm both VNet regions and price ingress and egress at each peering end. [`azapi_resource.hub`](../../terraform/main.tf), [`azurerm_virtual_network_peering.spoke`](../../terraform/main.tf)
- Quote NetApp backup storage, replication traffic and any cold-tier charges separately. [`azurerm_netapp_pool.site`](../../terraform/main.tf)
- Supply the deployment region or resolve the referenced parent location. [`azurerm_netapp_pool.site`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
