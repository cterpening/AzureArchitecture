# Architecture — Azure VPN Gateway

## Pattern
Encrypted site-to-site VPN connectivity between on-premises and Azure VNets.

## Topology

```
On-premises Network (192.168.0.0/24)
         │ IPsec/IKEv2 tunnel
         ▼
VPN Gateway (VpnGw1AZ, RouteBased)
         │
         ▼
Azure VNet (10.0.0.0/16)
  GatewaySubnet (10.0.255.0/27)
```

## Key Design Decisions

1. **VpnGw1AZ SKU** — up to 650 Mbps, 30 S2S tunnels
2. **RouteBased** — dynamic routing, supports BGP
3. **Standard public IP** — required for Active-Active HA
4. **GatewaySubnet /27** — minimum recommended size
