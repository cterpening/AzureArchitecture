# Architecture Decision Record — Azure Synapse Analytics End-to-End

## Status
Implemented

## Context

Enterprise analytics workloads require a unified platform for data ingestion, transformation, interactive SQL querying, and machine learning. Azure Synapse Analytics provides this through a single workspace integrating ADLS Gen2, Spark, serverless SQL, and optional dedicated SQL pools.

## Key Decisions

### AD-001: Three-Container ADLS Architecture

**Decision**: raw, curated, and synapse containers in a single ADLS Gen2 account.

**Rationale**: Separates landing zone (raw), analytics-ready (curated), and workspace artifacts (synapse). Enables independent lifecycle policies and access controls per layer.

### AD-002: Managed VNet

**Decision**: Enable `managed_virtual_network_enabled = true`.

**Rationale**: Managed VNet provides network isolation for Synapse pipelines, Spark jobs, and SQL pools without managing VNet resources manually. Required for managed private endpoints.

### AD-003: Spark Pool with Auto-Pause

**Decision**: MemoryOptimized Small pool (3–10 nodes) with 15-minute auto-pause.

**Rationale**: Auto-pause eliminates idle compute costs. Memory-optimized instances are recommended for ML workloads. Small size keeps costs low for dev/test.

### AD-004: Dedicated SQL Pool Optional

**Decision**: Dedicated SQL pool is disabled by default (`enable_dedicated_sql_pool = false`).

**Rationale**: Dedicated SQL pools carry significant cost ($730+/month for DW100c). Most dev/test workloads can use serverless SQL. Enable only for production DWH workloads.

## References

- [Synapse Analytics end-to-end](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end)
- [Synapse managed VNet](https://learn.microsoft.com/en-us/azure/synapse-analytics/security/synapse-workspace-managed-vnet)

---
*Made with IBM Bob — Azure Architecture Accelerator*
