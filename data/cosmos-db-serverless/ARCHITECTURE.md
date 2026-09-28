# Architecture: Azure Cosmos DB for NoSQL (Serverless)

## Design Decisions

### Serverless Capacity Mode
Serverless accounts do not provision RU/s — throughput is consumed on demand and billed per million RUs. Ideal for dev/test, event-driven, or spiky workloads. Cannot be converted to provisioned; create a new account to switch.

### Session Consistency
Session consistency provides monotonic reads/writes within a session (default and recommended for most applications). Offers better performance than Strong consistency with similar application-level guarantees.

### Partition Key `/id`
Using `/id` as the partition key creates a partition per document — suitable for point reads by ID. For large collections with range queries, choose a higher-cardinality partition key (e.g., `/userId`, `/tenantId`).

## Data Model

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
