# ExpressRoute + VPN Failover Hybrid Connectivity

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Dual hybrid connectivity pattern using Azure ExpressRoute as the primary path and an active-active VPN Gateway as the automatic failover. Both gateways share the GatewaySubnet in the hub VNet and use BGP for dynamic routing.

## Existing gateway deployments

Fresh deployments use VpnGw1AZ and ErGw1AZ with zone-redundant Standard static public IPs in a region supporting zones 1, 2 and 3. The AVM Bicep entry point uses `vNetGatewayConfig1`, `vNetGatewayConfig2` for the VPN IP configurations. The native Bicep entry point uses `vpnGwIpConfig`, `vpnGwIpConfigAA`. Check any external references to those nested IDs before switching entry points.

For an existing gateway, use the Azure guided migration first and validate tunnel connectivity, routes and public IPs before committing the migration. Changing a SKU or public IP zones in place can propose replacement and disrupt connections. Reconcile or import the resulting resource IDs in Terraform state, then review `terraform -chdir=terraform plan` or the Bicep what-if before applying the example. [VPN SKU migration](https://learn.microsoft.com/en-us/azure/vpn-gateway/gateway-sku-consolidation) and [ExpressRoute gateway migration](https://learn.microsoft.com/en-us/azure/expressroute/gateway-migration).

## Source

[ExpressRoute and site-to-site coexistence](https://learn.microsoft.com/en-us/azure/expressroute/expressroute-howto-coexist-resource-manager)

## Category

`networking`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **ExpressRoute Gateway** — primary path for on-premises connectivity (Standard SKU)
- **VPN Gateway** (active-active, BGP enabled) — failover path when ExpressRoute is unavailable
- **Hub VNet** — shared GatewaySubnet hosts both gateways
- **BGP** — enables automatic failover without manual route table changes

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_virtual_network` | Hub VNet with GatewaySubnet |
| `azurerm_virtual_network_gateway` (ER) | ExpressRoute gateway |
| `azurerm_virtual_network_gateway` (VPN) | Active-active VPN failover |
| `azurerm_public_ip` × 3 | PIPs for ER gateway and VPN gateway (AA pair) |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Prerequisites

- Azure subscription with network gateway quotas
- ExpressRoute circuit provisioned by a connectivity provider
- Terraform >= 1.3.0, AzureRM provider 5.16.0
- **Note**: gateway provisioning takes 25–45 minutes

## Usage

```bash
cd networking/expressroute-vpn-failover
terraform -chdir=terraform init
terraform -chdir=terraform apply -var="project_name=myproj" -var="environment=prod"
```

## Failover Behavior

| Scenario | Active Path |
|---|---|
| Normal operation | ExpressRoute (preferred via higher BGP local-pref) |
| ER circuit failure | VPN Gateway (auto-failover via BGP) |
| VPN failover | Both VPN peers active-active, no SPOF |

## Customization

- Use `ErGw1AZ` and `VpnGw1AZ` SKUs for zone-redundant gateways in production
- Add `azurerm_express_route_circuit_connection` to link to existing ER circuit
- Add spoke VNets with `azurerm_virtual_network_peering` to hub

## Operational Considerations

- Active-active VPN requires BGP — configure on-premises device accordingly
- ER gateway + VPN gateway in same VNet share GatewaySubnet
- Monitor gateway metrics via Log Analytics diagnostic settings

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.06 | $427.78 | $5,133.36 |
| Including example usage | $14.52 | $441.58 | $5,298.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Price the ErGw1AZ and VpnGw1AZ gateways in the deployment region. [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/)
- Both run 24/7 — consider reserved capacity

## Security Considerations

- DataClassification: Confidential — hybrid connectivity to on-premises
- Use Private Peering for ER (not Microsoft Peering) for corp network traffic
- Enable connection encryption for ER via MACsec or IPsec overlay

## Known Gaps

- ExpressRoute circuit connection not provisioned (requires provider and peering config)
- VPN Local Network Gateway not included — add after deployment with on-prem IP/CIDR

## Next Steps

- Add `azurerm_local_network_gateway` and `azurerm_virtual_network_gateway_connection`
- Configure BGP route filters for ER Microsoft Peering
- Add spoke VNets and route tables

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-ptn-alz-connectivity-hub-and-spoke-vnet 0.18.6](https://registry.terraform.io/modules/Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm/0.18.6/submodules/virtual-network-gateway). After initialization, run `python scripts/avm_terraform_plans.py networking/expressroute-vpn-failover/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/expressroute-vpn-failover/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/virtual-network-gateway 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-network-gateway/0.14.0/avm/res/network/virtual-network-gateway). For fresh deployments, the gateway module names its nested IP configurations vNetGatewayConfig1 and vNetGatewayConfig2 in slot order. Retain the original entry point for in-place adoption or dependencies on prior IP configuration IDs. Public IPs, subnets and gateway SKUs are compared independently.
