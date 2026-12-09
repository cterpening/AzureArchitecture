# Architecture — Classic Azure Cache for Redis (Pattern #95)

The cache resource in this starter uses classic Azure Cache for Redis. New customers lost access to Basic, Standard and Premium creation on April 1, 2026. Eligible existing customers can continue during the retirement period through September 30, 2028. For new workloads, evaluate Azure Managed Redis and verify client, cluster, authentication and region compatibility. [Microsoft Redis lifecycle update](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

Both templates configure Redis 6 on classic Premium. Microsoft lists 6.0 as the available classic Premium version. For a migration to Azure Managed Redis, validate the target tier, DNS, client authentication and cutover separately. [Redis versions by tier](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-how-to-upgrade)

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-<project>-<suffix>                              │
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Virtual Network: vnet-<project>-<suffix>  10.0.0.0/16       │   │
│  │                                                              │   │
│  │  ┌────────────────────────────────┐                          │   │
│  │  │  Subnet: snet-redis            │                          │   │
│  │  │  10.0.1.0/24                   │                          │   │
│  │  │                                │                          │   │
│  │  │  ┌─────────────────────────┐   │                          │   │
│  │  │  │  Private Endpoint        │   │                          │   │
│  │  │  │  pe-redis-<suffix>       │◄──┼── Application clients   │   │
│  │  │  └────────────┬────────────┘   │                          │   │
│  │  └───────────────┼────────────────┘                          │   │
│  │                  │                                            │   │
│  │          Private Link                                         │   │
│  │                  │                                            │   │
│  │  ┌───────────────▼────────────────┐                          │   │
│  │  │  Azure Cache for Redis          │                          │   │
│  │  │  redis-<project>-<suffix>       │                          │   │
│  │  │  Premium P1 | TLS 1.2+          │                          │   │
│  │  │  Redis 6 | allkeys-lru          │                          │   │
│  │  │  Identity: SystemAssigned       │                          │   │
│  │  └────────────────────────────────┘                          │   │
│  └──────────────────────────────────────────────────────────────┘   │
│                                                                     │
│  ┌──────────────────────────────┐                                   │
│  │  Log Analytics Workspace      │◄── Diagnostic Logs & Metrics     │
│  │  log-<project>-<suffix>       │    (ConnectedClientList,         │
│  └──────────────────────────────┘     AllMetrics)                   │
└─────────────────────────────────────────────────────────────────────┘
```

## Component Roles

### Azure Cache for Redis (Premium)
- **SKU**: Premium P family — enables VNet integration, persistence, geo-replication
- **Redis Version**: 7.x — latest stable with improved performance and security
- **Eviction Policy**: `allkeys-lru` — suitable for caching workloads where all keys may be evicted
- **TLS**: Minimum 1.2, non-SSL port disabled
- **Public Access**: Disabled — forces all traffic through private endpoint

### Private Endpoint
- Provides a private IP in the Redis subnet, routing traffic over the Azure backbone
- Decouples the Redis namespace from public DNS resolution
- `is_manual_connection = false` means Azure auto-approves the connection

### Virtual Network / Subnet
- Dedicated subnet `snet-redis` with `privateEndpointNetworkPolicies` disabled (required for private endpoints)
- Subnet is sized at `/24` (254 usable IPs) — adequate for endpoint NICs and growth

### Log Analytics Workspace
- Collects `ConnectedClientList` logs for connection auditing
- Collects `AllMetrics` for performance monitoring (cache hits, CPU, memory, connected clients)

## Network Flow

```
Application Pod / VM
        │
        │ Redis protocol (TLS, port 6380)
        ▼
Private Endpoint NIC (private IP in snet-redis)
        │
        │ Azure Private Link
        ▼
Azure Cache for Redis (internal)
        │
        │ Telemetry
        ▼
Log Analytics Workspace
```

## Security Controls

| Control | Implementation |
|---|---|
| Network isolation | Private endpoint, public access disabled |
| Encryption in transit | TLS 1.2 minimum, SSL-only |
| Identity | System-assigned managed identity |
| Data classification | Confidential (CAF tag) |
| Monitoring | Diagnostic settings → Log Analytics |

## Scaling Guidance

| Tier | Capacity | Max Memory | Max Connections |
|---|---|---|---|
| P1 | 1 | 6 GB | 7,500 |
| P2 | 1 | 13 GB | 15,000 |
| P3 | 1 | 26 GB | 30,000 |
| P4 | 1 | 53 GB | 40,000 |

Increase `capacity` variable for higher tiers. For geo-redundancy, enable geo-replication after deployment.

## Design Decisions

1. **Premium SKU required** for private endpoint support — the Basic/Standard tiers do not support VNet injection or private endpoints.
2. **`allkeys-lru`** chosen over `volatile-lru` because not all keys may have TTLs set by the application; this ensures graceful memory pressure handling.
3. **Redis version 7** provides LMPOP, ZMPOP, and improved multi-exec performance over version 6.
4. **No persistence configured** by default — for session cache patterns, AOF/RDB persistence should be enabled if durability is required.
