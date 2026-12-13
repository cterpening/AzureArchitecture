# Azure ExpressRoute and VPN Gateway Coexistence

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
This pattern deploys an ExpressRoute Gateway and VPN Gateway in the same GatewaySubnet, enabling coexistence failover where VPN serves as the backup path when an ExpressRoute circuit is unavailable. Based on the Microsoft Azure Architecture Center ExpressRoute + VPN failover reference architecture.

## Existing gateway deployments

To connect the ExpressRoute gateway to a carrier circuit, use the [private peering companion](private-peering/README.md). It orders the circuit, configures two BGP links after carrier activation and connects the selected gateway.

Fresh deployments use VpnGw2AZ and optional ErGw1AZ with zone-redundant Standard static public IPs in a region supporting zones 1, 2 and 3. The AVM Bicep entry point uses `vNetGatewayConfig1` for the VPN IP configuration. The native Bicep entry point uses `vpn-gw-ipconfig`. Check any external references to those nested IDs before switching entry points.

For an existing gateway, use the Azure guided migration first and validate tunnel connectivity, routes and public IPs before committing the migration. Changing a SKU or public IP zones in place can propose replacement and disrupt connections. Reconcile or import the resulting resource IDs in Terraform state, then review `terraform -chdir=terraform plan` or the Bicep what-if before applying the example. [VPN SKU migration](https://learn.microsoft.com/en-us/azure/vpn-gateway/gateway-sku-consolidation) and [ExpressRoute gateway migration](https://learn.microsoft.com/en-us/azure/expressroute/gateway-migration).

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
| VPN Gateway | `VpnGw2AZ`, RouteBased — coexistence requires Gw2+ |
| ExpressRoute Gateway | `ErGw1AZ` — optional via flag |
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
terraform -chdir=terraform init
terraform -chdir=terraform plan -out=tfplan
terraform -chdir=terraform apply tfplan
```

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $13.08 | $397.85 | $4,774.20 |
| Including example usage | $13.53 | $411.65 | $4,939.80 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->

- Gateway charges depend on the region, VPN SKU and whether ExpressRoute is enabled. [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/)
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

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/expressroute-vpn-coexist/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/virtual-network-gateway 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-network-gateway/0.14.0/avm/res/network/virtual-network-gateway). For fresh deployments, the gateway module names its nested IP configurations vNetGatewayConfig1 and vNetGatewayConfig2 in slot order. Retain the original entry point for in-place adoption or dependencies on prior IP configuration IDs. Public IPs, subnets and gateway SKUs are compared independently.
