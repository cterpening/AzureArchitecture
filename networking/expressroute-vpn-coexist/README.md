# Azure ExpressRoute and VPN Gateway Coexistence

## Summary
This pattern deploys an ExpressRoute Gateway and VPN Gateway in the same GatewaySubnet, enabling coexistence failover where VPN serves as the backup path when an ExpressRoute circuit is unavailable. Based on the Microsoft Azure Architecture Center ExpressRoute + VPN failover reference architecture.

## Source
- Architecture Reference: https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/expressroute-vpn-failover
- Implementation Status: Implemented

## Classification
- Category: networking
- Solution Slug: `expressroute-vpn-coexist`
- Tags: expressroute, vpn, coexistence, failover, hybrid, networking, terraform, caf

## Deployed Azure Resources

| Resource | Notes |
|---|---|
| Resource Group | Container for all resources |
| User Assigned Identity | CAF-compliant managed identity |
| Virtual Network | Single VNet with GatewaySubnet |
| GatewaySubnet | Shared by both gateways (required) |
| Public IP (VPN) | Static Standard SKU |
| Public IP (ER, optional) | Static Standard SKU — only when `enable_expressroute = true` |
| VPN Gateway | `VpnGw2`, RouteBased — coexistence requires Gw2+ |
| ExpressRoute Gateway | `Standard` — optional via flag |
| Local Network Gateway | Represents on-premises address space and VPN device IP |
| VPN Connection | IPsec tunnel to on-premises |
| Log Analytics Workspace | Diagnostic sink |
| Diagnostic Setting | allLogs from VPN Gateway |

## Prerequisites
- Non-overlapping address space for VNet and on-premises networks
- Public IP of on-premises VPN device for `onprem_gateway_ip`
- Pre-shared key for IPsec tunnel
- If enabling ExpressRoute: active ExpressRoute circuit provisioned by connectivity provider

## Variables

| Variable | Default | Description |
|---|---|---|
| `location` | `eastus` | Azure region |
| `vnet_address_space` | `10.0.0.0/16` | VNet address space |
| `gateway_subnet_prefix` | `10.0.255.0/27` | GatewaySubnet prefix |
| `onprem_address_space` | `192.168.0.0/16` | On-premises CIDR |
| `onprem_gateway_ip` | `1.2.3.4` | On-premises VPN device public IP |
| `shared_key` | _(sensitive)_ | IPsec pre-shared key |
| `enable_expressroute` | `false` | Deploy ER Gateway for coexistence |
| `environment` | `prod` | Environment tag |
| `workload` | `er-vpn-coexist` | Workload tag |
| `owner` | `network-team@example.com` | Owner tag |
| `cost_center` | `CC-NET-001` | Cost center tag |

## Deployment

```bash
cd networking/expressroute-vpn-coexist
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Cost Considerations
- **VPN Gateway VpnGw2**: ~$280/month
- **ExpressRoute Gateway Standard** (if enabled): ~$110/month
- Both gateways run continuously — use `enable_expressroute = false` until ER circuit is available
- Gateway deployment can take 30–45 minutes

## Known Gaps
- ExpressRoute circuit connection (`azurerm_express_route_circuit_connection`) not deployed — requires active circuit
- BGP not enabled on VPN Gateway — enable for dynamic route propagation in production
- No workload subnets beyond GatewaySubnet — add application subnets after deployment

## Terraform credentials

Inject `TF_VAR_shared_key` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Bicep deployment

The [Bicep entry point](bicep/main.bicep) deploys into a dedicated resource group in a region with three availability zones. Supply `onpremGatewayIp` and a secure `sharedKey` using a Key Vault parameter reference. It creates a route-based VpnGw2AZ gateway and tunnel. `enableExpressRoute=true` adds a separately billed ErGw1AZ gateway in the same GatewaySubnet. Connect the circuit and configure on-premises routing separately. `enableMonitoring=false` omits the workspace, monitoring identity and VPN diagnostics. Preview with `az deployment group what-if --resource-group <group> --template-file bicep/main.bicep --parameters @private.parameters.json`. For the local contract run `python bicep/tests/validate.py --bicep <cli>`. Existing Terraform deployments use their configured gateway SKUs and require a separate Azure gateway migration review before adopting the zone-redundant topology.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-ptn-alz-connectivity-hub-and-spoke-vnet 0.18.6](https://registry.terraform.io/modules/Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm/0.18.6/submodules/virtual-network-gateway). After initialization, run `python scripts/avm_terraform_plans.py networking/expressroute-vpn-coexist/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
