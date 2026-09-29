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
