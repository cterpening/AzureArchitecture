# Architecture — Availability Zones Pattern

The cache resource in this starter uses classic Azure Cache for Redis. New customers lost access to Basic, Standard and Premium creation on April 1, 2026. Eligible existing customers can continue during the retirement period through September 30, 2028. For new workloads, evaluate Azure Managed Redis and verify client, cluster, authentication and region compatibility. [Microsoft Redis lifecycle update](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

## Overview

Azure Availability Zones are physically separate datacenter facilities within an Azure region, each with independent power, cooling, and networking. Deploying resources across multiple zones protects against datacenter-level failures while staying within the same region — providing low-latency, high-availability at 99.99%+ SLA for zone-redundant services.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│  Region: East US (3 Availability Zones)                             │
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  VNet: 10.0.0.0/16 (spans all zones)                         │   │
│  │                                                              │   │
│  │  ┌─────────────────────────────────────────────────────────┐ │   │
│  │  │  Standard Load Balancer (zone-redundant frontend)       │ │   │
│  │  │  Public IP: zones [1,2,3]                               │ │   │
│  │  └────────────────────────────────────────────────────────┘ │   │
│  │                      │ distributes                          │   │
│  │          ┌───────────┴──────────┐                           │   │
│  │          ▼           ▼          ▼                           │   │
│  │  ┌─────────────┐ ┌────────┐ ┌────────┐                      │   │
│  │  │  Zone 1     │ │ Zone 2 │ │ Zone 3 │   VMSS (zone-bal.)   │   │
│  │  │  VM-1       │ │ VM-2   │ │ VM-3   │   Standard_D2s_v3    │   │
│  │  └─────────────┘ └────────┘ └────────┘                      │   │
│  │                                                              │   │
│  │  Redis Premium (zones [1,2]) — zone-redundant cache          │   │
│  └──────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────┘
```

## Components

### Standard Load Balancer
- `Standard` SKU required for zone support (Basic SKU = no zones)
- Frontend IP pinned to zones 1, 2, 3 — survives single-zone failure
- Zone-redundant SLA: 99.99%

### VMSS (Zone-Balanced)
- `zones = ["1","2","3"]` distributes VMs across all three zones
- `zone_balance = true` ensures equal distribution (1 VM per zone at count=3)
- During zone failure: 2/3 VMs remain available

### Redis Cache (Premium)
- `Premium` SKU with `zones = ["1","2"]` provides zone redundancy for cache
- Active geo-replication available as extension

## SLA Comparison

| Configuration | SLA |
|---|---|
| Single VM | 99.9% |
| Availability Set (2+ VMs) | 99.95% |
| Availability Zones (2+ VMs) | 99.99% |
| Zone-redundant managed services | 99.99%+ |

## Security Controls

| Control | Implementation |
|---|---|
| Network isolation | Dedicated subnets per tier |
| Identity | System-assigned MSI on VMSS |
| LB access | Standard SKU (supports NSG-based access) |

## References

- [Azure Availability Zones](https://learn.microsoft.com/en-us/azure/reliability/availability-zones-overview)
- [Zone-redundant VMSS](https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/virtual-machine-scale-sets-use-availability-zones)
- [Zone-redundant Redis](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-high-availability)
