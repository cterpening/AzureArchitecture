# Cache consistency and recovery

Cosmos DB is authoritative. [The API](app/api.py) partitions items by the authenticated caller's Entra tenant and object ID. A create starts at version 1. Each update or soft delete reads the current version and uses its Cosmos ETag as an If-Match condition. A conflict reloads the item and retries, up to five attempts before HTTP 409. All writers must follow this contract in one write region, including any independent importer. A hard delete is invisible to the latest-version change feed. Keep soft-deleted source items so the retained version stays valid when an item ID is reused. [Microsoft's cache versioning and deletion guidance](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/event-driven-cache-updates-azure-managed-redis-cosmos-db#version-aware-cache-updates)

## Request and recovery paths

```mermaid
flowchart TD
    caller["Caller with Cache.Items.ReadWrite"] -->|"HTTPS with Entra token"| api["App Service API"]
    api -->|"GET cached value or fill after a miss"| redis["Azure Managed Redis"]
    api -->|"Read source on cache miss or bypass, commit writes"| items["Cosmos DB: items"]
    items -->|"Committed latest-version change feed"| worker["Azure Function: refresh_cache"]
    worker -->|"Checkpoint progress"| leases["Cosmos DB: leases"]
    worker -->|"Compare versions and update atomically"| redis
    worker -->|"Record failed cache update"| failures["Cosmos DB: failures"]
    replay["Operator-run replay job"] -->|"Find pending work and mark resolved after success"| failures
    replay -->|"Read current authoritative item"| items
    replay -->|"Apply current version atomically"| redis
```

The API and worker share an S1 Linux plan. Both use the delegated `apps` subnet for outbound VNet access. The Redis and Cosmos names resolve to private endpoints on the separate `endpoints` subnet. The public HTTPS API validates a caller token before accessing data under its own managed identity. The worker has its own identity and uses a dedicated storage account for the Functions host. Run the optional replay job from a network with the same private data access. [Network resources](terraform/network.tf) · [Host and identity configuration](terraform/apps.tf)

## Reads and updates

Every cache key includes an opaque digest of the source partition and ID. The cached value and its version fence share a Redis hash slot. Values and tombstones expire after five minutes. The fence has no expiry and survives volatile-LRU eviction. A single Lua invocation compares zero-padded versions within the JSON safe-integer range, then writes the fence and value. Older updates are ignored. An equal-version change-feed replay leaves the value and its TTL alone. After eviction, a fresh strongly consistent Cosmos read can refill the missing value at the same version, including a tombstone. This exception keeps stable items cacheable while the fence continues to reject stale fills. [Atomic update and key format](app/cache.py)

Cache hits return the cached value, including a 404 for a tombstone. Cache misses read Cosmos and use the same atomic fill. Redis errors trigger a five-second, per-process cache bypass. During this period Cosmos absorbs the read traffic. A Cosmos dependency failure returns HTTP 503. Cache fills and source events can race, so a caller may briefly observe an earlier source version. Source writes complete independently of Redis.

## Failure handling

The [change-feed function](app/function_app.py) uses the pre-created lease container and starts a new lease set at the beginning of the feed. Batches contain up to 50 items. Transient Redis connection, timeout and token acquisition or renewal failures get up to three attempts with bounded exponential delay. If the attempts fail, the worker creates a Cosmos failure record keyed by source identity and version. The record contains the intended operation, attempt count, error type and timestamps. A duplicate create preserves the original record and any previous resolution. If the failure store is unavailable, the invocation fails and its exponential Functions retry policy retains the failed batch. An invalid source document also fails its batch and needs correction at the source.

Run [the replay job](app/replay.py) from a host that resolves the private endpoints. Supply `COSMOS__accountEndpoint` and `REDIS_HOST`, the application dependencies, and an Entra identity with data-reader access to `items`, contributor access to `failures` and a Redis database assignment. The job uses `DefaultAzureCredential`. Run `python replay.py` from the application directory and inspect its exit status. It rereads the current source, applies the same version comparison and conditionally marks the record resolved only after success. A failed operation leaves the record pending. A source version behind the queued version, or a missing source item, needs investigation. Schedule the job and monitor the unresolved count and oldest age for your workload. [Azure Cosmos data roles](https://learn.microsoft.com/azure/cosmos-db/nosql/reference-data-plane-security)

## Operational boundaries

- Size Redis for version fences as well as expiring values. Fence memory grows with unique item IDs. Retire fences only when older requests and replays can no longer arrive. After complete Redis data loss, pause reads and writers, drain in-flight work, rebuild from current authoritative items including tombstones, then resume the worker and clients. A retained Cosmos lease alone cannot repopulate a lost cache.
- Redis and Cosmos expose private endpoints to the VNet. Both application hosts use the public Azure environment and separate managed identities. The cache token provider refreshes Entra credentials for long-lived Redis connections. The Azure Managed Redis database assignment uses its supported default access policy. Separate deployments are appropriate where other applications must not share that cache boundary. [Redis authentication](https://learn.microsoft.com/azure/redis/python-get-started) · [Private Link](https://learn.microsoft.com/azure/redis/private-link)
- A single write region preserves source ordering. Configure multi-region conflict resolution before changing that assumption. High availability on Redis does not make the API or source multi-region. No performance or availability target has been measured for this starter.
- Workspace diagnostics export Cosmos request logs and the app console and Function logs. Redis hits, misses and latency are available as platform metrics. Configure workspace access and retention for request metadata. Load testing, production alert rules, cross-region failover, distributed tracing and per-key cache-fill coordination require environment-specific work. [Cosmos monitoring](https://learn.microsoft.com/azure/cosmos-db/monitor-resource-logs) · [Managed Redis metrics](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-cache-redisenterprise-metrics)
