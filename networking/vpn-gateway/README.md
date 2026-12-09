# Azure VPN Gateway

Pattern #177 — Site-to-site IPsec VPN connectivity using Azure VPN Gateway.

## Overview

Azure VPN Gateway connects on-premises networks to Azure virtual networks over an encrypted IPsec/IKE tunnel. This pattern deploys VNet, GatewaySubnet, public IP, and VPN Gateway.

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

## References

- [Azure VPN Gateway overview](https://learn.microsoft.com/en-us/azure/vpn-gateway/vpn-gateway-about-vpngateways)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-ptn-alz-connectivity-hub-and-spoke-vnet 0.18.6](https://registry.terraform.io/modules/Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm/0.18.6/submodules/virtual-network-gateway). After initialization, run `python scripts/avm_terraform_plans.py networking/vpn-gateway/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
