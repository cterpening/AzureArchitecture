# Architecture Decision Record — Azure Cosmos DB Multi-Region Write

## Status
Implemented

## Context

Global applications require low-latency reads and writes from multiple regions. Azure Cosmos DB provides a globally distributed NoSQL database with configurable consistency levels, automatic failover, and multi-region write capability.

## Key Decisions

### AD-001: Multi-Region Writes Enabled

**Decision**: Enable `enable_multiple_write_locations = true`.

**Rationale**: Applications can write to the nearest region, reducing write latency. Conflicts are resolved using last-write-wins (or custom conflict resolution policies).

### AD-002: Session Consistency as Default

**Decision**: Default consistency level is `Session`.

**Rationale**: Session consistency guarantees reads reflect the user's own writes. It provides a balance of consistency and performance suitable for most web and mobile applications.

### AD-003: Dynamic Database/Container Map

**Decision**: The `databases` variable is a nested map that drives `for_each` iteration.

**Rationale**: Teams can define all database structures in `terraform/terraform.tfvars` without modifying HCL. New databases or containers are added by extending the map.

### AD-004: RBAC via Cosmos DB SQL Role Assignments

**Decision**: Access granted via `azurerm_cosmosdb_sql_role_assignment` with built-in `Cosmos DB Built-in Data Contributor` role.

**Rationale**: Cosmos DB RBAC eliminates connection string / primary key usage. The managed identity receives data plane access without exposing account keys.

## References

- [Cosmos DB multi-region writes](https://learn.microsoft.com/en-us/azure/cosmos-db/multi-region-writes)
- [Cosmos DB consistency levels](https://learn.microsoft.com/en-us/azure/cosmos-db/consistency-levels)
- [RBAC for Cosmos DB](https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-setup-rbac)

---
*Made with IBM Bob — Azure Architecture Accelerator*
