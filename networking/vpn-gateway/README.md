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
