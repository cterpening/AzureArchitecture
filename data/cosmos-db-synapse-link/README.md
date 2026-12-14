# Pattern #108 — Azure Cosmos DB Synapse Link (HTAP)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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

Native Terraform pins AzureRM 5.16.0. For an existing Synapse Link deployment, set `ARM_SUBSCRIPTION_ID`, back up state, and run `terraform init -upgrade` followed by a saved plan. Confirm that `telemetry` retains the single `/deviceId` hash key and 400 RU/s and that analytical retention remains unlimited. Review any proposed container replacement before applying. The storage account retains the AzureRM 3.x defaults that permit cross-tenant replication and per-container public access settings. [Provider upgrade guidance](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

```hcl
module "cosmos_synapse" {
  source               = "./data/cosmos-db-synapse-link/terraform"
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

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-documentdb-databaseaccount 0.13.0](https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm/0.13.0), [avm-res-synapse-workspace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-synapse-workspace/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/cosmos-db-synapse-link/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/synapse/workspace 0.16.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/synapse/workspace/0.16.0/avm/res/synapse/workspace). The module passes the storage resource ID alongside the existing DFS URL, and omits an empty SQL password. Managed VNet workspaces retain the specified connectivity and the original SQL credentials.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.77 | $23.36 | $280.32 |
| Including example usage | $1.23 | $37.34 | $448.13 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
