# Architecture — Azure Cosmos DB for PostgreSQL (Citus)

Azure Cosmos DB for PostgreSQL is on a retirement path. Microsoft recommends Azure Database for PostgreSQL elastic clusters for new projects. This sample describes existing clusters. Validate Citus features, extensions, shard topology and recovery requirements when planning a migration. [Microsoft product guidance](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/introduction)

## Citus Cluster Architecture

```
Client Applications
        │ psql / JDBC (SSL)
        ▼
┌──────────────────────────────┐
│  Coordinator Node            │
│  GeneralPurpose 2 vCores     │
│  Distributes queries         │
│  Routes to shards            │
└──────────┬───────────────────┘
           │ Internal Citus protocol
    ┌──────┴──────┐
    │             │
    ▼             ▼
┌─────────┐  ┌─────────┐
│ Worker  │  │ Worker  │
│ Node 0  │  │ Node 1  │
│ 2 vCore │  │ 2 vCore │
│ 128 GB  │  │ 128 GB  │
└─────────┘  └─────────┘
```

## Distribution Strategies

| Strategy | Use Case |
|---|---|
| Row-based distribution | Hash shard key; most OLTP workloads |
| Reference tables | Replicated to all workers for JOINs |
| Local tables | Coordinator-only; small lookup data |

## Scaling

- **Scale up**: Increase vCores/storage per node
- **Scale out**: Add worker nodes (rebalances automatically)
- **HA**: Enable standby replicas on coordinator + each worker

## Use Cases

| Workload | Example |
|---|---|
| Multi-tenant SaaS | Shard by tenant_id |
| Real-time analytics | Shard by time dimension |
| Time-series | TimescaleDB extension |
| Geospatial | PostGIS extension |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
