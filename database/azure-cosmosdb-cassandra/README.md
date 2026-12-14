# Azure CosmosDB Cassandra API

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #206 — Azure Cosmos DB with Cassandra API, multi-region geo-replication, and bounded staleness consistency.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_cosmosdb_account` | Cosmos DB account (Cassandra) |
| `azurerm_cosmosdb_cassandra_keyspace` | Cassandra keyspace |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-documentdb-databaseaccount 0.13.0](https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm/0.13.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/azure-cosmosdb-cassandra/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/document-db/database-account 0.21.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/document-db/database-account/0.21.2/avm/res/document-db/database-account). When unspecified, the account uses TLS 1.2, the public endpoint, key-based access, and periodic geo-redundant backups every four hours with eight hours of retention. Database throughput, account capacity mode, failover locations and consistency follow the original starter.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.54 | $46.72 | $560.64 |
| Including example usage | $1.99 | $60.52 | $726.24 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
