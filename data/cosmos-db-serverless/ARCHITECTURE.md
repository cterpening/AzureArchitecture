# Architecture: Azure Cosmos DB for NoSQL (Serverless)

## Design Decisions

### Serverless Capacity Mode
Serverless accounts consume request units on demand and suit variable workloads. Microsoft supports an in-place switch from serverless to manual provisioned throughput for eligible accounts. Review the migration conditions before changing an existing deployment. [Capacity-mode migration](https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-change-capacity-mode)

### Session Consistency
Session consistency provides monotonic reads/writes within a session (default and recommended for most applications). Offers better performance than Strong consistency with similar application-level guarantees.

### Partition Key `/id`
Using `/id` as the partition key creates a partition per document — suitable for point reads by ID. For large collections with range queries, choose a higher-cardinality partition key (e.g., `/userId`, `/tenantId`).

## Data Model

The optional contact outbox partitions immutable events and the contact document by `/contactId`. Separate containers hold relay leases and the durable consumer view. [Outbox state and recovery](OUTBOX.md)

The independent retention workflow groups hot records by tenant in Cosmos and uses the same tenant and item ID to find either regional Table copy. A durable scan cursor tracks expiry separately from the change-feed lease checkpoints. [Archive workflow](ARCHIVE.md)

```
Account: cosmos-cosmos-dev
└─ Database: db-cosmos
    └─ Container: items   (partition key: /id)
        ├─ { "id": "1", "type": "order", "data": {...} }
        ├─ { "id": "2", "type": "product", "data": {...} }
        └─ ...
```

## Security Architecture

| Control | Implementation |
|---|---|
| Authentication | RBAC (`Cosmos DB Built-in Data Contributor`) or primary key |
| Network | Public (restrict with IP firewall or Private Endpoint in prod) |
| Identity | SystemAssigned for credential-less access |
| Encryption | AES-256 at rest (platform-managed) |
| CAF tagging | All 6 mandatory tags applied |
