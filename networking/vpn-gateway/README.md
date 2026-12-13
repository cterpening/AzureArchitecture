# Azure VPN Gateway

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #177 — Site-to-site IPsec VPN connectivity using Azure VPN Gateway.

## Overview

Azure VPN Gateway connects on-premises networks to Azure virtual networks over an encrypted IPsec/IKE tunnel. This pattern deploys VNet, GatewaySubnet, public IP, and VPN Gateway.

## Existing gateway deployments

Fresh deployments use VpnGw1AZ with zone-redundant Standard static public IPs in a region supporting zones 1, 2 and 3. The AVM Bicep entry point uses `vNetGatewayConfig1` for the VPN IP configuration. The native Bicep entry point uses `vnetGatewayConfig`. Check any external references to those nested IDs before switching entry points.

For an existing gateway, use the Azure guided migration first and validate tunnel connectivity, routes and public IPs before committing the migration. Changing a SKU or public IP zones in place can propose replacement and disrupt connections. Reconcile or import the resulting resource IDs in Terraform state, then review `terraform -chdir=terraform plan` or the Bicep what-if before applying the example. [VPN SKU migration](https://learn.microsoft.com/en-us/azure/vpn-gateway/gateway-sku-consolidation).

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| VNet | `Microsoft.Network/virtualNetworks` | Azure network |
| GatewaySubnet | Subnet | Required for gateway |
| Public IP | `Microsoft.Network/publicIPAddresses` | Gateway endpoint |
| VPN Gateway | `Microsoft.Network/virtualNetworkGateways` | VPN hub |

## Post-Deploy

```bash
# Create local network gateway (on-premises representation)
az network local-gateway create --name lgw-onprem \
  --resource-group rg-vpngw-prod \
  --gateway-ip-address <onprem-public-ip> \
  --local-address-prefixes 192.168.0.0/24
```

## Extend an existing AD domain

The [two-replica domain-services pilot](domain-replicas/README.md) uses the private connection for replication and verifies that a client can authenticate through the surviving replica during an outage.

## References

- [Azure VPN Gateway overview](https://learn.microsoft.com/en-us/azure/vpn-gateway/vpn-gateway-about-vpngateways)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-ptn-alz-connectivity-hub-and-spoke-vnet 0.18.6](https://registry.terraform.io/modules/Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm/0.18.6/submodules/virtual-network-gateway). After initialization, run `python scripts/avm_terraform_plans.py networking/vpn-gateway/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/vpn-gateway/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/virtual-network-gateway 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-network-gateway/0.14.0/avm/res/network/virtual-network-gateway). For fresh deployments, the gateway module names its nested IP configurations vNetGatewayConfig1 and vNetGatewayConfig2 in slot order. Retain the original entry point for in-place adoption or dependencies on prior IP configuration IDs. Public IPs, subnets and gateway SKUs are compared independently.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.16 | $156.95 | $1,883.40 |
| Including example usage | $5.61 | $170.75 | $2,049.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
