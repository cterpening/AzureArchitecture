# Architecture: Azure Traffic Manager

## Design Decisions

### DNS-Based vs Proxy-Based Load Balancing
Traffic Manager is a **DNS-based** global load balancer — it does not sit in the data path. When a client resolves the Traffic Manager FQDN, it receives the IP of the currently active endpoint. This means:
- No per-request latency overhead from Traffic Manager
- Failover time is bounded by DNS TTL (30s) + health probe interval
- Cannot inspect or modify HTTP headers (use Front Door for that)

### Priority Routing
Priority routing sends all traffic to the primary endpoint until it fails health probes, then fails over to secondary. Suitable for active/passive DR patterns.

### Health Probe Design
Probes hit `HTTPS /health` every 30 seconds with a 9-second timeout. After 3 consecutive failures, the endpoint is marked degraded and removed from DNS responses.

## Routing Methods Comparison

| Method | Use Case |
|---|---|
| Priority | Active/passive failover |
| Weighted | Blue/green, gradual traffic shifting |
| Performance | Route to lowest-latency endpoint per client |
| Geographic | Data sovereignty, regional compliance |
| Subnet | Fixed routing by client IP range |
| MultiValue | Return multiple endpoints (IPv4/IPv6) |

## Component Diagram

```
Internet Client
   │
   │ DNS query: tm-profile-dev-sandbox.trafficmanager.net
   ▼
Azure Traffic Manager (DNS-based, global)
   │ health checks every 30s
   │
   ├─── Endpoint 1 (Priority=1, Enabled)
   │     └─ app-tm-primary-dev.azurewebsites.net  [eastus2]
   │         App Service Plan (B1 Linux)
   │         Identity: SystemAssigned
   │
   └─── Endpoint 2 (Priority=2, Enabled, standby)
         └─ app-tm-secondary-dev.azurewebsites.net  [westus2]
             App Service Plan (B1 Linux)
             Identity: SystemAssigned
```

## Failover Flow

```
Normal state:
  DNS → Primary (eastus2) IP

Primary health check fails × 3:
  Primary marked Degraded

After DNS TTL expires (30s):
  DNS → Secondary (westus2) IP

Primary recovers:
  Primary marked Online → DNS shifts back after TTL
```

## Security Architecture

| Control | Implementation |
|---|---|
| Transport | HTTPS-only on both App Services |
| Identity | SystemAssigned managed identity on each App Service |
| Health probes | HTTPS endpoint only (no HTTP fallback) |
| CAF tagging | All 6 mandatory tags applied |

## High Availability

- Primary and secondary in separate Azure regions for region-level resilience
- Traffic Manager itself is a globally distributed, highly available DNS service (99.99% SLA)
- Combine with geo-redundant database (Cosmos DB multi-region or SQL geo-replication) for full DR
