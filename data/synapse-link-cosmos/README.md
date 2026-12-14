# Azure Synapse Link for Cosmos DB

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Existing Synapse Link projects only. Microsoft directs new Cosmos DB analytical workloads to Fabric mirroring. A migration requires a Fabric capacity, database eligibility review and validation of the downstream queries before retiring the analytical store. [Microsoft Synapse Link guidance](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link)

Apply the configuration only to the state of an existing Synapse Link project. A plan that creates a new analytics-enabled Cosmos account needs a new-project design using [Fabric mirroring for Cosmos DB](https://learn.microsoft.com/en-us/fabric/mirroring/azure-cosmos-db).

Pattern #260 — Deploy Azure Synapse Analytics workspace with a Cosmos DB account (analytical store enabled) for HTAP zero-ETL analytics.

The [Bicep template](bicep/main.bicep) requires the secure parameter `sqlAdministratorLoginPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_storage_account` | ADLS Gen2 for Synapse |
| `azurerm_storage_data_lake_gen2_filesystem` | Synapse filesystem |
| `azurerm_synapse_workspace` | Synapse Analytics workspace |
| `azurerm_cosmosdb_account` | Cosmos DB with analytical store enabled |
| `azurerm_cosmosdb_sql_database` + container | SQL API database, container with `analytical_storage_ttl = -1` |

## Notes
- `analytical_storage_enabled = true` on Cosmos DB account enables Synapse Link
- `analytical_storage_ttl = -1` on container = infinite retention in analytical store
- Synapse Link eliminates ETL: Cosmos DB transactional data flows to Synapse columnar store automatically

## Terraform credentials

Native Terraform pins AzureRM 5.16.0. For an existing Synapse Link deployment, set `ARM_SUBSCRIPTION_ID`, back up state, and run `terraform init -upgrade` followed by a saved plan. Confirm that `container-items` retains the single `/id` hash key and its existing throughput and that analytical retention remains unlimited. Review any proposed container replacement before applying. The storage account retains the AzureRM 3.x defaults that permit cross-tenant replication and per-container public access settings. [Provider upgrade guidance](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

Inject `TF_VAR_sql_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-synapse-workspace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-synapse-workspace/azurerm/0.2.0), [avm-res-documentdb-databaseaccount 0.13.0](https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm/0.13.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/synapse-link-cosmos/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/synapse/workspace 0.16.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/synapse/workspace/0.16.0/avm/res/synapse/workspace). The module passes the storage resource ID alongside the existing DFS URL, and omits an empty SQL password. Managed VNet workspaces retain the specified connectivity and the original SQL credentials.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $13.98 | $167.81 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
