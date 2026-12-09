# ExpressRoute + VPN Failover Hybrid Connectivity

## Summary

Dual hybrid connectivity pattern using Azure ExpressRoute as the primary path and an active-active VPN Gateway as the automatic failover. Both gateways share the GatewaySubnet in the hub VNet and use BGP for dynamic routing.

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
- Terraform >= 1.0, AzureRM provider ~> 3.0
- **Note**: gateway provisioning takes 25–45 minutes

## Usage

```bash
cd networking/expressroute-vpn-failover
terraform init
terraform apply -var="project_name=myproj" -var="environment=prod"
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

- ER gateway Standard: ~$0.19/hour
- VPN Gateway VpnGw1: ~$0.19/hour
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

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-ptn-alz-connectivity-hub-and-spoke-vnet 0.18.6](https://registry.terraform.io/modules/Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm/0.18.6/submodules/virtual-network-gateway). After initialization, run `python scripts/avm_terraform_plans.py networking/expressroute-vpn-failover/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
