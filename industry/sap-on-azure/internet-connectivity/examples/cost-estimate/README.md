# Cost estimate for `industry/sap-on-azure/internet-connectivity`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Select the hub region and measure WAF v2 capacity as the gateway scales from two to eight instances. Add the public IP, firewall traffic, hub peering and logs.

## What to confirm

- Confirm both VNet regions and price ingress and egress at each peering end. [`azurerm_virtual_network_peering.perimeter`](../../terraform/firewall.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.gateway`](../../terraform/gateway.tf)
- Supply the deployment region or resolve the referenced parent location. [`azurerm_public_ip.gateway`](../../terraform/gateway.tf), [`azurerm_application_gateway.sap`](../../terraform/gateway.tf)
- Check WAF policy, rule and request charges by gateway SKU. [`azurerm_web_application_firewall_policy.sap`](../../terraform/gateway.tf)
- Verify billable capacity-unit hours, CAPTCHA sessions and bandwidth. [`azurerm_application_gateway.sap`](../../terraform/gateway.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
