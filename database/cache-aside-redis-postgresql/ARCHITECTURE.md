# Cache-aside request and recovery paths

```mermaid
flowchart LR
    C[Client with Entra access token] -->|HTTPS| A[App Service API]
    A -->|Private endpoint, TLS and Entra| R[Azure Managed Redis]
    A -->|Private endpoint, TLS and Entra| P[(PostgreSQL catalog and invalidation outbox)]
    A --> L[Log Analytics workspace]
    R --> L
    P --> L
```

The API validates the token issuer, tenant, signature, expiration, audience and application role before reading or writing. Each key hashes the caller namespace and item ID under a schema-version prefix. The public App Service endpoint accepts HTTPS. VNet integration and linked private DNS zones route outbound data traffic to the two private endpoints. Each data service disables public access and static password/key authentication. Azure provisions App Service's system-assigned principal and a Redis data-policy assignment. The PostgreSQL administrator binds the same object ID to a database role and grants access to the two tables using `app/bootstrap.sql`.

**Reads.** A Redis hit avoids PostgreSQL. On a miss, the API obtains a transaction-scoped advisory lock for the key, reads the current value, and stores it with a TTL capped at `CACHE_TTL` seconds (default 60) and up to ten percent random variation. A missing row returns HTTP 404. A failed Redis read bypasses the cache for three seconds in that worker. A failed fill still returns the PostgreSQL value. The per-worker concurrency limit is four database transactions. A busy worker or unavailable authoritative store on a miss returns HTTP 503. Size the database for a cold cache and test the fallback concurrency and database connections at the intended worker and instance counts.

**Writes.** Under the same per-key lock, a PUT or DELETE changes PostgreSQL and records the affected key in an outbox in one transaction. After commit, the API attempts Redis invalidation, with one short retry. Failed writes leave the previous cache entry intact. Repeated writes coalesce pending invalidations for a key. The API holds the per-key transaction lock through cache fills and invalidations so an earlier read cannot repopulate a key after a later invalidation. Every external writer must follow the same locking and outbox protocol.

**Recovery.** A read can still see a cached value between a PostgreSQL commit and successful invalidation. If Redis continues serving old values while invalidation is unavailable, the TTL bounds their lifetime. The replay command reissues an idempotent delete and removes its outbox row under the same lock. A crash after the Redis delete leaves an intent that can safely repeat. The starter logs workload outcomes to App Service and exports console logs and platform metrics, PostgreSQL logs/metrics and Redis metrics when monitoring is enabled. Monitor backlog size (`SELECT count(*) FROM cache_invalidations`) and reconcile it after outages.

This single-region example serves one small string per caller and item. It illustrates private data-plane access, managed identities and a durable invalidation workflow. Regional failover, an automatic replay schedule, upstream registration, alert thresholds and workload-specific capacity testing remain deployment choices. [Azure Architecture Center reference](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/cache-aside-azure-managed-redis-postgresql) · [Managed Redis private endpoints](https://learn.microsoft.com/en-us/azure/redis/private-link) · [PostgreSQL private endpoints](https://learn.microsoft.com/en-us/azure/postgresql/network/how-to-networking-servers-deployed-public-access-add-private-endpoint)
