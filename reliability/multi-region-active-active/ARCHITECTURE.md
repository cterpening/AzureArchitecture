# Architecture — Multi-region Active-Active

## Overview

The multi-region active-active pattern deploys identical application instances in two or more Azure regions and uses Azure Front Door to distribute traffic across all of them simultaneously. Unlike active-passive (warm standby), both regions serve production traffic at all times, providing zero-downtime failover and reduced latency by routing users to the nearest healthy region.

## Architecture Diagram

```
                         Internet
                            │
                            ▼
             ┌──────────────────────────────┐
             │  Azure Front Door Standard   │
             │  afd-multi-region-aa-dev     │
             │  Endpoint: *.z01.azurefd.net │
             │                              │
             │  Origin Group: fog-multi...  │
             │  Health Probe: /health HTTPS │
             │  LB: Weighted (500/500)      │
             └──────────┬───────────────────┘
                        │
          ┌─────────────┴─────────────┐
          │ Weight=500                │ Weight=500
          ▼                           ▼
┌───────────────────┐       ┌───────────────────┐
│  East US          │       │  West US 2        │
│  app-...-primary  │       │  app-...-secondary│
│  App Service P1v3 │       │  App Service P1v3 │
│  MSI: System      │       │  MSI: System      │
└───────────────────┘       └───────────────────┘
```

## Traffic Routing

| Origin | Priority | Weight | Behavior |
|---|---|---|---|
| East US | 1 | 500 | Active — serves 50% of traffic |
| West US 2 | 1 | 500 | Active — serves 50% of traffic |

Both priorities are equal (`priority = 1`). Front Door load-balances using the weight ratio. If one origin fails health probes, all traffic shifts to the healthy origin automatically.

## Components

### Azure Front Door
- Global anycast network — routes users to the closest Front Door PoP
- SSL/TLS offload at the edge
- Health probe: `HEAD /health` every 30s — fails origin after 3/4 unhealthy samples
- HTTPS redirect enforced — HTTP traffic redirected to HTTPS

### App Service (×2)
- `P1v3` for production-grade performance
- `always_on = true` — prevents cold starts
- System-assigned MSI for downstream service auth

## Database Considerations

| Pattern | Recommendation |
|---|---|
| Full active-active | Cosmos DB multi-write (multi-master) |
| Active-active with replica | Azure SQL geo-replication (readable secondary) |
| Cache | Azure Cache for Redis geo-replication |

## Security Controls

| Control | Implementation |
|---|---|
| TLS termination | Front Door edge (TLS 1.2+) |
| Identity | System-assigned MSI on App Services |
| WAF | Front Door WAF policy (extend pattern) |
| Origin restriction | Lock App Service to Front Door IPs (X-Azure-FDID header) |

## References

- [Multi-region active-active architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/multi-region)
- [Azure Front Door load balancing](https://learn.microsoft.com/en-us/azure/frontdoor/routing-methods)
- [App Service + Front Door](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-app-service)
