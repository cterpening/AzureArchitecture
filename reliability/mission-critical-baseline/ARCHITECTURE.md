# Architecture — Azure Mission-Critical Baseline

## Design Goals

| Goal | Mechanism |
|---|---|
| 99.99%+ availability | Multi-region active/active stamps |
| Global performance | Azure Front Door anycast routing |
| Data durability | Cosmos DB multi-region with zone redundancy |
| Security | WAF Prevention, Key Vault deny-all, managed identity |
| Observability | Log Analytics + diagnostic settings on all tiers |

## Component Diagram

```
Internet
   │
   ▼
┌──────────────────────────────────┐
│   Azure Front Door Premium       │
│   + WAF (Prevention, DRS 1.0)    │
└──────┬───────────────────────────┘
       │ Route by latency
   ┌───┴─────┐
   │         │
   ▼         ▼
┌─────────┐ ┌──────────┐
│ AKS     │ │ AKS      │
│ Primary │ │ Secondary│
│ (EUS)   │ │ (WUS2)   │
│ Zone 1-3│ │ Zone 1-3 │
└────┬────┘ └────┬─────┘
     │            │
     └──────┬─────┘
            ▼
  ┌──────────────────────┐
  │   Cosmos DB Global   │
  │   SQL API            │
  │   EUS (W0) + WUS2(W1)│
  └──────────────────────┘
            │
  ┌─────────▼──────────┐
  │  Event Hubs        │
  │  health-events     │
  └────────────────────┘
```

## Reliability Targets

| Tier | Target SLA |
|---|---|
| Front Door | 99.99% |
| AKS (zone-redundant) | 99.95% |
| Cosmos DB (multi-region) | 99.999% |
| Composite | ~99.99% |

## Stamp Independence

Each AKS stamp is fully independent:
- Separate node pools in Availability Zones 1, 2, 3
- Auto-scaling from N to 3×N nodes
- Shared Log Analytics workspace for cross-region correlation

## Network Design

- Front Door routes to the lowest-latency healthy stamp
- WAF evaluates every request before routing to origin
- AKS network plugin: Azure CNI (for node-level IP assignment)
- Load balancer: Standard SKU (required for zone redundancy)

## Data Tier

- Cosmos DB SQL API with `Session` consistency by default
- Zone-redundant replication in both regions
- Container partitioned by `/tenantId` for even distribution
- Event Hubs carries health signals from each stamp health probe

## Security Design

| Control | Implementation |
|---|---|
| WAF | Front Door Premium DRS 1.0 in Prevention mode |
| Secrets | Key Vault Premium, purge protection, deny-all network |
| Identity | AKS system-assigned + kubelet identity |
| Encryption | Cosmos DB and Event Hubs encrypted at rest by default |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
