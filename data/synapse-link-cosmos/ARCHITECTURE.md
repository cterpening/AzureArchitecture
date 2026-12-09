# Architecture — Azure Synapse Link for Cosmos DB

Existing Synapse Link projects only. Microsoft directs new Cosmos DB analytical workloads to Fabric mirroring. A migration requires a Fabric capacity, database eligibility review and validation of the downstream queries before retiring the analytical store. [Microsoft Synapse Link guidance](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link)
## Overview
Azure Synapse Link creates a tight integration between Cosmos DB and Synapse Analytics. The analytical store is a column-oriented copy of the transactional data, updated automatically with no ETL pipeline. Synapse Spark or Synapse SQL Serverless can query it directly for BI, ML, and analytics workloads.

## Architecture Diagram
```
Cosmos DB Transactional Store (row-based)
  └── Synapse Link (auto-sync) → Analytical Store (columnar)
                                      └── Synapse Spark / SQL Serverless queries
```

## References
- [Azure Synapse Link overview](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link)
