# Pattern #108 — Azure Cosmos DB Synapse Link (HTAP)

Existing Synapse Link projects only. Microsoft directs new Cosmos DB analytical workloads to Fabric mirroring. A migration requires a Fabric capacity, database eligibility review and validation of the downstream queries before retiring the analytical store. [Microsoft Synapse Link guidance](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link)

Apply the configuration only to the state of an existing Synapse Link project. A plan that creates a new analytics-enabled Cosmos account needs a new-project design using [Fabric mirroring for Cosmos DB](https://learn.microsoft.com/en-us/fabric/mirroring/azure-cosmos-db).

## Overview

Deploys **Azure Cosmos DB** with Synapse Link (analytical store) enabled, an **Azure Synapse Analytics** workspace backed by ADLS Gen2, and a telemetry container wired for zero-ETL analytics. Synapse Link lets Spark/SQL pools query Cosmos DB without impacting transactional throughput.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Container for all resources |
| Log Analytics Workspace | `law-<project>-<suffix>` | Query statistics log sink |
| Cosmos DB Account | `cosmos-<project>-<suffix>` | Transactional + analytical store |
| SQL Database | `analyticsdb` | Cosmos DB database |
| SQL Container | `telemetry` | Partitioned by `/deviceId`, analytical TTL=-1 |
| Storage Account (ADLS Gen2) | `st<project><suffix>` | Synapse primary storage |
| Data Lake Filesystem | `synapse-fs` | Synapse workspace filesystem |
| Synapse Workspace | `syn-<project>-<suffix>` | Analytics runtime |
| Diagnostic Setting | `diag-cosmos-<suffix>` | DataPlane + query logs |

## Prerequisites

- `synapse_sql_password` must be at least 8 characters (required, no default)
- `Microsoft.DocumentDB` and `Microsoft.Synapse` providers registered
- Synapse Link is a one-way enablement — once enabled on a Cosmos DB account it cannot be disabled

## Usage

### Terraform

```hcl
module "cosmos_synapse" {
  source               = "./data/cosmos-db-synapse-link"
  project_name         = "myproject"
  environment          = "dev"
  location             = "eastus"
  synapse_sql_password = var.synapse_password
  owner                = "data-team"
  cost_center          = "CC-5001"
}
```

## Inputs

| Variable | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name, max 14 chars |
| `environment` | string | — | Environment label |
| `location` | string | — | Azure region |
| `synapse_sql_password` | string | — | Synapse SQL admin password (sensitive) |
| `log_retention_days` | number | `30` | Log retention in days |

## Outputs

| Output | Description |
|---|---|
| `cosmosdb_endpoint` | Cosmos DB document endpoint |
| `synapse_workspace_name` | Synapse workspace name |
| `storage_account_name` | ADLS Gen2 account name |
| `log_analytics_workspace_id` | Workspace resource ID |
