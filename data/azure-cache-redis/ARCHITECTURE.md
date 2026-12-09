# Architecture — Azure Cache for Redis

The cache resource in this starter uses classic Azure Cache for Redis. New customers lost access to Basic, Standard and Premium creation on April 1, 2026. Eligible existing customers can continue during the retirement period through September 30, 2028. For new workloads, evaluate Azure Managed Redis and verify client, cluster, authentication and region compatibility. [Microsoft Redis lifecycle update](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

## Design Goals

| Goal | Mechanism |
|---|---|
| Low-latency data access | In-memory Redis key/value store |
| Secure credential storage | Key Vault for connection string secret |
| Application integration | App Service reads Redis from app settings |
| Observability | ConnectedClientList + AllMetrics → Log Analytics |
| High availability (Premium) | Zone-redundant + geo-replication + RDB backup |

## Component Diagram

```
             ┌─────────────────────────────────┐
             │  App Service (Node 24 LTS)       │
             │  app-<project>-<env>             │
             │  - REDIS_CONNECTION_STRING (KV)  │
             │  - App Insights integration      │
             └──────────────┬──────────────────┘
                            │ TCP 6380 (SSL)
                            ▼
             ┌─────────────────────────────────┐
             │  Azure Cache for Redis           │
             │  Standard C1 (1 GB)             │
             │  - TLS 1.2 minimum              │
             │  - allkeys-lru eviction         │
             │  - No non-SSL port              │
             └──────────────┬──────────────────┘
                            │ Diagnostics
                            ▼
             ┌─────────────────────────────────┐
             │  Log Analytics Workspace         │
             │  ConnectedClientList + Metrics   │
             └─────────────────────────────────┘
```

## Caching Patterns Supported

| Pattern | Description |
|---|---|
| Cache-aside | Application checks cache before DB query |
| Session state | Store user sessions in Redis instead of sticky sessions |
| Pub/Sub | Event fan-out using Redis channels |
| Leaderboard | Sorted sets for real-time ranking |
| Rate limiting | Atomic increment for request throttling |

## SKU Comparison

| SKU | Capacity | Zone Redundant | Geo-Replication | RDB Backup |
|---|---|---|---|---|
| Basic | C0–C6 | ❌ | ❌ | ❌ |
| Standard | C0–C6 | ❌ | ❌ | ❌ |
| Premium | P1–P5 | ✅ (zones 1,2) | ✅ | ✅ |

## Security Design

| Control | Implementation |
|---|---|
| Transport security | TLS 1.2 minimum, non-SSL port disabled |
| Credential storage | Key Vault RBAC mode; App Service identity as reader |
| Eviction policy | `allkeys-lru` prevents out-of-memory conditions |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
