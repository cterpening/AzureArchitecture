# Architecture — Azure SQL Database Elastic Pools

## Design Goals

| Goal | Mechanism |
|---|---|
| Multi-tenant cost efficiency | Shared DTU pool across tenant databases |
| Burst management | Per-database max DTU cap (50 DTU) |
| Security | AAD admin, managed identity, TLS 1.2 |
| Observability | SQL audit events + basic metrics → Log Analytics |

## Resource Sharing Model

```
┌─────────────────────────────────────────────────────┐
│               Elastic Pool (Standard 100 DTU)        │
│               ep-<project>-<env>                     │
│                                                      │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐ │
│  │ sqldb-       │ │ sqldb-       │ │ sqldb-       │ │
│  │ tenant-a     │ │ tenant-b     │ │ tenant-c     │ │
│  │ Min: 0 DTU   │ │ Min: 0 DTU   │ │ Min: 0 DTU   │ │
│  │ Max: 50 DTU  │ │ Max: 50 DTU  │ │ Max: 50 DTU  │ │
│  └──────────────┘ └──────────────┘ └──────────────┘ │
│                                                      │
│  Combined burst: up to 100 DTU shared                │
└─────────────────────────────────────────────────────┘
                      │
                 SQL Server
                 sql-<project>-<env>
                 - TLS 1.2
                 - AAD admin
                 - System-assigned MI
```

## DTU Allocation Strategy

| Setting | Value | Purpose |
|---|---|---|
| Pool total DTU | 100 | Shared pool ceiling |
| DB min DTU | 0 | No guaranteed compute (cost-optimised) |
| DB max DTU | 50 | No single tenant can consume > 50% of pool |
| Pool max size | 100 GB | Total data across all tenant DBs |

## Scaling Options

| Approach | When |
|---|---|
| Increase pool DTU | All tenants are bursting simultaneously |
| Move DB out of pool | Tenant needs dedicated SLA (move to single DB) |
| Add tenants to pool | Up to 100 DBs per Standard pool |
| Upgrade to vCore | Premium/Business Critical for higher SLA |

## Security Design

| Control | Implementation |
|---|---|
| Authentication | AAD admin (object ID of deployer principal) |
| SQL auth | Admin login available as fallback |
| Network | Azure Services firewall rule only |
| Transport | TLS 1.2 minimum |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags. Tenant databases additionally carry a `Tenant` tag.
