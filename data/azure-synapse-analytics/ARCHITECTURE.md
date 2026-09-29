# Architecture — Azure Synapse Analytics

## Pattern
Unified analytics workspace for SQL pools, Spark pools, pipelines, and data exploration.

## Components

```
ADLS Gen2 (HNS enabled)
       │
       ▼
Synapse Workspace
  ├── Dedicated SQL Pool (DW)
  ├── Serverless SQL Pool
  ├── Apache Spark Pool
  ├── Synapse Pipelines (ADF-compatible)
  └── Synapse Link (Cosmos DB / SQL)
```

## Key Design Decisions

1. **HNS-enabled storage** — hierarchical namespace for Spark + SQL
2. **System identity** for Storage Blob Data Contributor role
3. **Serverless SQL pool** — query lake directly, no provisioning
