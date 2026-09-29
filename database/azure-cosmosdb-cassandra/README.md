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
