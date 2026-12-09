# Azure Cosmos DB for MongoDB

Pattern #259 — Deploy Cosmos DB with MongoDB API (v4.2), Session consistency, and a collection with a unique `_id` index.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_cosmosdb_account` | Cosmos DB MongoDB API, Session consistency |
| `azurerm_cosmosdb_mongo_database` | MongoDB database |
| `azurerm_cosmosdb_mongo_collection` | MongoDB collection with `_id` index |

## Notes
- MongoDB v4.2 wire protocol supported — drop-in replacement for self-managed MongoDB
- System-assigned MSI for downstream Key Vault access
- Add geo-location blocks for multi-region writes

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-documentdb-databaseaccount 0.13.0](https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm/0.13.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
