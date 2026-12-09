# Azure CosmosDB Cassandra API

Pattern #206 — Azure Cosmos DB with Cassandra API, multi-region geo-replication, and bounded staleness consistency.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_cosmosdb_account` | Cosmos DB account (Cassandra) |
| `azurerm_cosmosdb_cassandra_keyspace` | Cassandra keyspace |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-documentdb-databaseaccount 0.13.0](https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm/0.13.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
