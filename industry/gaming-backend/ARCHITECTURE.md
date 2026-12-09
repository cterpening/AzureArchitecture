# Architecture Decision Record — Gaming Backend Services

The cache resource in this starter uses classic Azure Cache for Redis. New customers lost access to Basic, Standard and Premium creation on April 1, 2026. Eligible existing customers can continue during the retirement period through September 30, 2028. For new workloads, evaluate Azure Managed Redis and verify client, cluster, authentication and region compatibility. [Microsoft Redis lifecycle update](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

## Detailed Architecture Diagram

```
Internet / Game Clients
        │
        │  HTTPS
        ▼
┌───────────────────────────────────────────────────────────────────────┐
│                      Azure Front Door (optional)                      │
│  SKU: Standard  ·  Origin: Storage blob host  ·  Health: /health     │
│  Cache: IgnoreQueryString  ·  Compression: json, css, html, …        │
└───────────────────────────────┬───────────────────────────────────────┘
                                │  /game-assets/*
                                ▼
                    ┌───────────────────────┐
                    │   Storage Account     │
                    │  game-assets (blob)   │
                    │  player-saves (priv.) │
                    │  telemetry-archive    │
                    └───────────────────────┘

        │  Game / Player API calls
        ▼
┌───────────────────────────────────────────────────────────────────────┐
│                   API Management (optional)                           │
│  game-api  /game  ·  player-api  /player                             │
│  Policy: rate-limit 100/60s per subscription + CORS                  │
└───────────────────────────────┬───────────────────────────────────────┘
                                │
                                ▼
┌───────────────────────────────────────────────────────────────────────┐
│                       Virtual Network (10.20.0.0/16)                 │
│                                                                       │
│  ┌─────────────────────────────────────────────────────────────────┐ │
│  │  snet-aks (10.20.1.0/24)                                        │ │
│  │                                                                 │ │
│  │  ┌───────────────────────────────────────────────────────────┐  │ │
│  │  │  AKS Cluster                                              │  │ │
│  │  │  Network: Azure CNI  ·  Policy: Azure                    │  │ │
│  │  │                                                           │  │ │
│  │  │  ┌─────────────────────┐  ┌─────────────────────────┐   │  │ │
│  │  │  │  System Node Pool   │  │  Game Server Pool       │   │  │ │
│  │  │  │  Standard_D2ds_v5  │  │  Standard_F8s_v2        │   │  │ │
│  │  │  │  count: 2          │  │  min: var / max: var     │   │  │ │
│  │  │  │  OS: Linux         │  │  taint: game-server      │   │  │ │
│  │  │  └─────────────────────┘  │  NoSchedule             │   │  │ │
│  │  │                           └─────────────────────────┘   │  │ │
│  │  └───────────────────────────────────────────────────────────┘  │ │
│  └─────────────────────────────────────────────────────────────────┘ │
│                                                                       │
│  ┌─────────────────────────────────────────────────────────────────┐ │
│  │  snet-data (10.20.2.0/24)  ·  deny-internet-inbound rule       │ │
│  │                                                                 │ │
│  │   Cosmos DB account ◄──► Redis Cache                           │ │
│  │   (private endpoints via subnet PE network policies)           │ │
│  └─────────────────────────────────────────────────────────────────┘ │
│                                                                       │
│  ┌─────────────────────────────────────────────────────────────────┐ │
│  │  snet-apim (10.20.3.0/24)  ·  API Management (optional)        │ │
│  └─────────────────────────────────────────────────────────────────┘ │
└───────────────────────────────────────────────────────────────────────┘
                                │
       ┌────────────────────────┼────────────────────────┐
       ▼                        ▼                        ▼
┌─────────────┐       ┌──────────────────┐    ┌─────────────────────┐
│  Key Vault  │       │   Event Hubs     │    │   Web PubSub        │
│  RBAC mode  │       │  Namespace Std   │    │   (optional)        │
│  Secrets:   │       │  ┌────────────┐  │    │  Hub: game-events   │
│  · redis cs │       │  │ telemetry  │  │    │  anon: disabled     │
│  · cosmos cs│       │  │ matchmkng  │  │    │  AAD auth: enabled  │
│  · eh send  │       │  │ audit      │  │    └─────────────────────┘
└─────────────┘       │  └────────────┘  │
                       │  auto-inflate×10│
                       └──────────────────┘
                                │
       ┌────────────────────────▼────────────────────────┐
       │           Log Analytics Workspace                │
       │   AKS diag · Cosmos diag · Redis diag · APIM   │
       │   ┌──────────────────────────────────────────┐  │
       │   │  Application Insights (workspace-based)  │  │
       │   └──────────────────────────────────────────┘  │
       └──────────────────────────────────────────────────┘
```

## Key Design Decisions

### 1. AKS Node Pool Isolation via Taints

Game server pods must be scheduled only on the dedicated `F8s_v2` node pool to avoid resource contention with cluster-level services. The node pool is configured with:

```
node_labels = { "workload-type" = "game-server" }
node_taints = ["workload-type=game-server:NoSchedule"]
```

This means a game server Deployment **must** declare the matching toleration or it will not schedule. This is intentional — a misconfigured deployment fails visibly rather than silently consuming system node capacity.

### 2. Cosmos DB Multi-Container Design

The four containers are partitioned to match their dominant access pattern:

| Container | Partition Key | Reasoning |
|-----------|--------------|-----------|
| `players` | `/playerId` | Reads are by player; writes are per-player events |
| `game-sessions` | `/sessionId` | Sessions are created and queried by session ID |
| `leaderboard` | `/gameMode` | Cross-player queries scoped to a game mode |
| `inventory` | `/playerId` | Co-located with player for transactional reads |

The `game-sessions` container has a TTL of 86 400 s (24 h) at the container level. Sessions that are not explicitly closed are automatically purged. Active sessions should have their TTL extended on each activity.

The `leaderboard` container includes a composite index on `(gameMode ASC, score DESC)` to support range queries like "top 100 players for mode X."

### 3. Redis Eviction and Patch Schedule

Redis is configured with `allkeys-lru` eviction policy. This is deliberate for gaming workloads: the cache is treated as ephemeral — if memory pressure causes eviction, the game server falls back to Cosmos DB for a cache miss, and the item is re-cached on next write. This avoids OOM errors in burst scenarios.

The patch schedule is set to Sunday 02:00 UTC — lowest expected player activity for a global game. Redis Standard SKU does not guarantee zero downtime during patching; the game server should implement retry logic with exponential back-off.

### 4. Event Hubs Auto-Inflate

The namespace is configured with `auto_inflate_enabled = true` and `maximum_throughput_units = 10`. This handles burst telemetry during peak play hours without manual TU adjustments. The trade-off is cost variability; set a budget alert on the Event Hubs namespace for production.

Partition counts are sized for parallelism:
- **telemetry** (8 partitions): matches the game server pool default concurrency; multiple analytics consumers can read in parallel
- **matchmaking** (4 partitions): lower throughput, matches a typical matchmaker worker count
- **audit** (4 partitions): compliance retention 7 days; lower write frequency

### 5. Web PubSub Security

When `enable_web_pubsub = true`, the hub is created with:
- `anonymous_connections_policy = "deny"` — all connections require a signed client access URL
- `aad_auth_enabled = true` — tokens are validated against Azure AD
- `local_auth_enabled = false` — the primary connection key is disabled

The event handler URIs are set to placeholder values. Replace them with the actual game server ingress URLs post-deploy.

### 6. Front Door Cache Strategy

Game assets (textures, audio, maps) are static binaries. The Front Door route uses `IgnoreQueryString` caching — the same origin response is returned regardless of query parameters. This prevents cache fragmentation from cache-busting query strings added by client build pipelines.

Cache compression is enabled for text-based assets (JSON configs, SVG sprites) but not for pre-compressed formats like DDS, OGG, or WebP.

### 7. Key Vault RBAC vs. Access Policies

Key Vault is provisioned with `enable_rbac_authorization = true`. Role assignments instead of access policies are preferred because:
- They are visible in standard Azure RBAC tooling
- They support Conditional Access and PIM
- Granting access to new workloads does not require the deploying identity to have Key Vault Administrator; only the resource-level RBAC

The deployer receives Key Vault Administrator during `terraform -chdir=terraform apply` to store initial secrets. In production, this role should be removed or scoped to a break-glass identity after initial provisioning.

### 8. API Management Rate Limit Scope

The rate-limit policy is keyed on `context.Subscription.Id`. This means:
- Each game studio or integration partner gets an independent quota
- Individual players are not rate-limited at the APIM layer (they authenticate to the game server, which enforces per-player limits)
- The CORS policy uses `<origin>*</origin>` — suitable for game clients but should be tightened to known origins in production

## Data Flow: Game Session Lifecycle

```
Client connects
  → APIM (auth subscription key)
  → Game Server Pod (AKS)
    → Redis: create session key (TTL 24h)
    → Cosmos DB: write game-sessions record
    → Event Hubs / telemetry: session-started event

During play
  → Game Server Pod
    → Redis: heartbeat (reset TTL)
    → Event Hubs / telemetry: per-action events
    → Web PubSub: broadcast state to connected clients

Session ends
  → Game Server Pod
    → Cosmos DB: update game-sessions (status=completed)
    → Redis: delete session key
    → Cosmos DB / leaderboard: upsert score
    → Event Hubs / audit: session-ended event
```

## Security Posture

| Control | Implementation |
|---------|---------------|
| Identity | System-assigned managed identities per service; user RBAC assignments |
| Secrets | Key Vault RBAC; no connection strings in environment variables |
| Network | NSG deny-internet-inbound on data subnet; HTTPS-only enforced |
| TLS | Redis min TLS 1.2; Storage HTTPS-only; APIM HTTPS protocols only |
| Container security | AKS Azure Policy add-on; node OS auto-upgrade channel |
| Public blob access | Storage has `allow_nested_items_to_be_public = false`; game-assets container explicitly sets blob access |
| Key Vault | Soft delete 7 days; purge protection enabled in production |
| APIM | Subscription required on all APIs; rate limiting on all routes |

## Scalability Considerations

### AKS Game Server Scaling

The `gamesvr` node pool autoscales between `game_node_min_count` and `game_node_max_count`. For predictable scaling:

1. Use the [KEDA](https://keda.sh) scaler with an Event Hubs trigger on the `matchmaking` hub
2. Configure pod disruption budgets for game server Deployments
3. Use graceful termination (`preStop` hooks) so in-progress game sessions are not interrupted during scale-in

### Cosmos DB Throughput Management

All containers use autoscale with a max of 4 000 RU. For production:
- Monitor `NormalizedRUConsumption` — the pre-wired alert fires at 80%
- Increase `autoscale_max_throughput` per container independently
- Consider dedicated throughput for `leaderboard` if cross-partition fan-out queries are frequent

### Multi-Region Deployment

Add regions to `cosmos_additional_regions` to enable Cosmos DB multi-region writes. Each additional region incurs the full RU cost. Pair with Azure Front Door custom origins to route game API traffic to the nearest region.

## Operational Runbooks

### Check AKS Node Pool Status

```bash
RG=$(terraform -chdir=terraform output -raw resource_group_name)
CLUSTER=$(terraform -chdir=terraform output -raw aks_cluster_name)
az aks nodepool list --resource-group "$RG" --cluster-name "$CLUSTER" \
  --query "[].{name:name, count:count, state:provisioningState}" -o table
```

### View Cosmos DB Request Unit Consumption

```bash
COSMOS=$(terraform -chdir=terraform output -raw cosmos_account_name)
az monitor metrics list \
  --resource "/subscriptions/<SUB>/resourceGroups/<RG>/providers/Microsoft.DocumentDB/databaseAccounts/$COSMOS" \
  --metric "NormalizedRUConsumption" \
  --interval PT5M \
  --query "value[0].timeseries[0].data[-5:].{time:timeStamp, ru:average}" \
  -o table
```

### Rotate Redis Connection String in Key Vault

```bash
# Regenerate primary key in Redis
az redis regenerate-keys --resource-group "$RG" --name "$REDIS_NAME" --key-type Primary

# Update Key Vault secret
NEW_CS=$(az redis list-keys --resource-group "$RG" --name "$REDIS_NAME" \
  --query primaryConnectionString -o tsv)
az keyvault secret set --vault-name "$KV_NAME" \
  --name redis-connection-string --value "$NEW_CS"
```

Game server pods using the CSI secrets driver will pick up the updated secret on next mount refresh.

## References

- [AKS Best Practices — Multi-tenant Clusters](https://learn.microsoft.com/azure/aks/operator-best-practices-cluster-isolation)
- [Cosmos DB Partitioning Guide](https://learn.microsoft.com/azure/cosmos-db/partitioning-overview)
- [Azure Cache for Redis — Best Practices](https://learn.microsoft.com/azure/azure-cache-for-redis/cache-best-practices-development)
- [Event Hubs Auto-inflate](https://learn.microsoft.com/azure/event-hubs/event-hubs-auto-inflate)
- [Web PubSub — Hub Settings](https://learn.microsoft.com/azure/azure-web-pubsub/concept-service-internals)
- [API Management Rate Limiting](https://learn.microsoft.com/azure/api-management/rate-limit-by-key-policy)
- [Azure Front Door Caching](https://learn.microsoft.com/azure/frontdoor/front-door-caching)
