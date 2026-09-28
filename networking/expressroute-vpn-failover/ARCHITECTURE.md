# Architecture — ExpressRoute + VPN Failover Hybrid Connectivity

## Design Decisions

- **Active-active VPN** — two tunnel endpoints for no-single-point-of-failure failover
- **BGP on both gateways** — automatic failover without manual route table edits
- **Standard ER gateway** — supports most deployment sizes; upgrade to HighPerformance for >2 Gbps
- **DataClassification: Confidential** — on-premises traffic is business-critical

## Failover Topology

```
On-Premises Network
       │
   ┌───┴────────────────────────────┐
   │  ExpressRoute Circuit           │
   │  (primary, ~ms latency)         │  VPN (IPsec/IKEv2 failover)
   └────────────┐                   │
                ▼                   ▼
      ExpressRoute Gateway    VPN Gateway (active-active)
             │                     │
             └────────┬────────────┘
                      │
               Hub VNet (GatewaySubnet)
                      │
              Spoke VNets (peered)
```

## BGP Failover

- ER gateway announces on-premises routes with higher BGP weight
- VPN gateway announces same routes as backup
- When ER fails, VPN routes take precedence automatically
- Recovery is ~30-60 seconds depending on BGP hold timer

## SKU Selection Guide

| Scenario | ER SKU | VPN SKU |
|---|---|---|
| Dev/Test | Standard | VpnGw1 |
| Production | HighPerformance | VpnGw2AZ |
| Ultra-high bandwidth | UltraPerformance | VpnGw3AZ |

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Confidential |
