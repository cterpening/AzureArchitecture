# Architecture — Pattern #108: Azure Cosmos DB Synapse Link (HTAP)

Existing Synapse Link projects only. Microsoft directs new Cosmos DB analytical workloads to Fabric mirroring. A migration requires a Fabric capacity, database eligibility review and validation of the downstream queries before retiring the analytical store. [Microsoft Synapse Link guidance](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link)

## Design

Hybrid Transactional/Analytical Processing (HTAP) via Synapse Link eliminates the need for a separate ETL pipeline. Cosmos DB maintains two internal column stores (row for OLTP, columnar for OLAP). Synapse Spark/SQL pools read the columnar store directly over a private channel with no RU consumption impact on the transactional workload.

## Component Diagram

```
  IoT / App Writes                    Analytics Queries
        │                                    │
        ▼                                    ▼
┌───────────────────────────────────────────────────────┐
│  Resource Group                                        │
│                                                        │
│  ┌──────────────────────────────────────────────┐     │
│  │  Cosmos DB Account (GlobalDocumentDB)        │     │
│  │  analytical_storage_enabled = true           │     │
│  │                                              │     │
│  │  analyticsdb / telemetry (partitioned by     │     │
│  │  /deviceId, analytical_storage_ttl=-1)       │     │
│  │                                              │     │
│  │  Row store ◄─── OLTP reads/writes            │     │
│  │  Column store ──────────────────────────┐   │     │
│  └──────────────────────────────────────────│───┘     │
│                                             │          │
│  ┌──────────────────────────────────────────▼───┐     │
│  │  Synapse Workspace (managed VNET)            │     │
│  │  Spark / Serverless SQL pools                │     │
│  │  └── ADLS Gen2 (synapse-fs)                  │     │
│  └──────────────────────────────────────────────┘     │
│                                                        │
│  ┌────────────────────────────┐                       │
│  │  Log Analytics Workspace   │◄── DataPlaneRequests  │
│  └────────────────────────────┘                       │
└───────────────────────────────────────────────────────┘
```

## Security Model

| Concern | Control |
|---|---|
| Synapse isolation | Managed VNET — no public data exfiltration |
| Cosmos DB identity | System-assigned MSI |
| SQL admin | Password-based (store in Key Vault post-deploy) |
| Analytical store | Read-only from Synapse; no write-back path |

## Key Design Decisions

- **analytical_storage_ttl=-1**: Keeps all analytical data indefinitely; set a positive TTL (seconds) to auto-expire.
- **WellDefined schema**: Enables efficient columnar encoding; use FullFidelity if schema varies widely.
- **throughput=400 RU/s**: Minimum for dev/test; scale up for production ingestion rates.
