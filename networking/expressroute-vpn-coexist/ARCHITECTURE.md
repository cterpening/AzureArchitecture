# ExpressRoute + VPN Coexistence — Detailed Design

## Overview
This pattern places an ExpressRoute Gateway and a VPN Gateway in the same GatewaySubnet within a single VNet. The VPN gateway provides an IPsec backup path that activates when the ExpressRoute circuit is unavailable, delivering hybrid network resilience without a second circuit.

## Architecture Diagram

```text
┌──────────────────────────────────────────────────────────────────────┐
│                        Azure Subscription                            │
│                                                                      │
│  ┌────────────────── Resource Group ──────────────────────────────┐  │
│  │                                                                │  │
│  │  ┌──────────── Virtual Network (10.0.0.0/16) ───────────────┐  │  │
│  │  │                                                          │  │  │
│  │  │  GatewaySubnet (10.0.255.0/27)                          │  │  │
│  │  │  ┌──────────────────┐   ┌──────────────────────────┐    │  │  │
│  │  │  │  VPN Gateway     │   │  ExpressRoute Gateway    │    │  │  │
│  │  │  │  VpnGw2          │   │  Standard (optional)     │    │  │  │
│  │  │  │  RouteBased      │   │                          │    │  │  │
│  │  │  └────────┬─────────┘   └────────────┬─────────────┘    │  │  │
│  │  └───────────┼──────────────────────────┼──────────────────┘  │  │
│  │              │                          │                      │  │
│  │              │ IPsec (backup)           │ Private peering      │  │
│  │              ▼                          ▼                      │  │
│  │  ┌──────── On-Premises ────────────────────────────────────┐  │  │
│  │  │  Local Network Gateway → VPN Device (onprem_gateway_ip) │  │  │
│  │  │  Address Space: onprem_address_space                    │  │  │
│  │  └─────────────────────────────────────────────────────────┘  │  │
│  │                                                                │  │
│  │  ┌── Log Analytics ──────────────────────────────────────────┐ │  │
│  │  │  Diagnostic Setting → VPN Gateway (allLogs + AllMetrics)  │ │  │
│  │  └───────────────────────────────────────────────────────────┘ │  │
│  └────────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────────┘
```

## Design Decisions

### 1. VpnGw2 SKU Required for Coexistence
**Decision**: Use `sku = "VpnGw2"` for the VPN Gateway.

**Rationale**:
- Coexistence with ExpressRoute requires VpnGw1 or higher — Basic SKU is not supported
- VpnGw2 provides higher aggregate throughput (1.25 Gbps vs 0.65 Gbps for Gw1)
- VpnGw2 supports up to 30 S2S tunnels

### 2. Shared GatewaySubnet
**Decision**: Both gateways share a single GatewaySubnet.

**Rationale**:
- Azure requires both gateways to be in the same GatewaySubnet for coexistence
- The subnet must be named exactly `GatewaySubnet` — this is an Azure platform constraint
- /27 provides 32 addresses, sufficient for both gateway IP configurations

### 3. ExpressRoute Gateway Optional
**Decision**: `enable_expressroute = false` by default.

**Rationale**:
- ER Gateway cannot be deployed without an active circuit peering connection
- Deploying it prematurely wastes ~$110/month
- VPN-only deployment is functional for immediate S2S connectivity

### 4. Static Routing (BGP Disabled)
**Decision**: `enable_bgp = false` on VPN Gateway.

**Rationale**:
- Simpler for sandbox environments with a single site
- Static route via local network gateway covers most single-branch scenarios

**Trade-offs**:
- Production multi-site or active-active deployments should enable BGP for dynamic route propagation

## Security Model
- Pre-shared key is `sensitive = true` — masked in Terraform plan output
- Default PSK is a <supply securely at runtime> — **must be overridden before deployment**
- All 6 CAF tags applied — enables Policy-based governance
- Diagnostic logs on VPN Gateway provide tunnel event and IKE audit trail

## Operational Guidance

### Verifying VPN Tunnel
```bash
az network vpn-connection show \
  --resource-group rg-er-vpn-coexist-prod \
  --name con-vpn-er-vpn-coexist-prod \
  --query connectionStatus
```

### Enabling ExpressRoute After Circuit Provisioning
```bash
terraform apply -var="enable_expressroute=true"
```
Then add `azurerm_express_route_circuit_connection` referencing the circuit authorization key.

### BGP for Production
Set `enable_bgp = true` on the VPN gateway and configure `bgp_settings` with a private ASN for dynamic route exchange with on-premises routers.

## Known Limitations
- No BGP configuration — static routing only in this base template
- No active-active VPN Gateway — single tunnel, no redundancy on Azure side
- ER circuit connection not deployed — requires external circuit provisioning
- No workload subnets beyond GatewaySubnet
