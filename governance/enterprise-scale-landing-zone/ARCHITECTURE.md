# Architecture — Azure Landing Zone (Enterprise Scale)

## Management Group Hierarchy

```
Tenant Root Group
      │
      └── mg-<project>-lz (Landing Zone Root)
              │
              ├── mg-<project>-platform (Platform)
              │       Shared services, connectivity, identity
              │
              └── mg-<project>-workloads (Workloads)
                      Application subscriptions
                      Policy: require tags on resource groups
```

## Hub-and-Spoke Connectivity

```
┌───────────────────────────────────────────┐
│  Connectivity RG                          │
│  rg-<project>-connectivity                │
│                                           │
│  Hub VNet 10.0.0.0/16                     │
│  ┌──────────────┐  ┌──────────────────┐   │
│  │GatewaySubnet │  │AzureFirewallSubnet│  │
│  │10.0.0.0/27   │  │10.0.1.0/26       │  │
│  │(GW reserved) │  │Azure Firewall Std│  │
│  └──────────────┘  └──────────────────┘   │
│                           │               │
│                           │ Egress/Ingress│
│                           ▼               │
│                    Public Internet /      │
│                    On-premises (via GW)   │
└───────────────────────────────────────────┘
         │ VNet Peering (per spoke)
         ▼
   Spoke VNets (workload subscriptions)
```

## Resource Group Taxonomy

| RG | Purpose | Owner |
|---|---|---|
| `rg-connectivity` | Hub VNet, Firewall, ExpressRoute GW | Network team |
| `rg-identity` | Domain controllers, AAD DS | Identity team |
| `rg-management` | Log Analytics, Automation, Defender | Ops team |

## Policy Governance

| Policy | Scope | Mode |
|---|---|---|
| Require tags on RGs | Workloads MG | Audit (DoNotEnforce) |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
