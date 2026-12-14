# Azure Cosmos DB for MongoDB

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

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

## AVM compatibility

**Bicep.** The original Mongo database has no shared database throughput. All 42 published account releases select the MongoDB account kind only when a database is supplied. All 42 matching database modules assign a minimum of 400 shared RU/s. This changes billing and throughput ownership. [Source 1](https://github.com/Azure/bicep-registry-modules/blob/avm/res/document-db/database-account/0.21.2/avm/res/document-db/database-account/main.bicep) · [Source 2](https://github.com/Azure/bicep-registry-modules/blob/avm/res/document-db/database-account/0.21.2/avm/res/document-db/database-account/mongodb-database/main.bicep) · [Source 3](https://mcr.microsoft.com/v2/bicep/avm/res/document-db/database-account/tags/list)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
