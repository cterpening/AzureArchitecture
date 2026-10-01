# CAF Assessment — Gaming Backend

**Last assessed:** 2026-10-02
**Pattern:** `industry/gaming-backend/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 4/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 5/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 17/24 total checks passed (~71%)

---

## Reliability

### ✅ Compliant
- `azurerm_cosmosdb_account` supports dynamic `cosmos_additional_regions` for geo-replication with `backup.type = "Periodic"` and `retention_in_hours = 720`
- `azurerm_cdn_frontdoor_profile` (optional via `var.enable_front_door`) provides global load balancing with health probes
- `azurerm_kubernetes_cluster.main` node pools defined in `networking.tf` with separate AKS and data subnets

### ❌ Gaps
- `azurerm_cosmosdb_account` has `public_network_access_enabled = true` and `is_virtual_network_filter_enabled = false` — no network-level restriction
- No AKS node pool zone-redundancy (`zones = ["1","2","3"]`) configured in `game-servers.tf`

---

## Security

### ✅ Compliant
- `azurerm_key_vault` has `enable_rbac_authorization = true`; RBAC assignments grant AKS and APIM least-privilege `Key Vault Secrets User`
- Connection strings (Redis, Cosmos DB, Event Hubs) stored as `azurerm_key_vault_secret` — no plain-text secrets in Terraform state
- NSG `nsg-data` has explicit `DenyInternetInbound` rule at priority 4096; data subnet has `private_endpoint_network_policies_enabled = false`
- `azurerm_cdn_frontdoor_profile` uses `Standard_AzureFrontDoor` SKU; HTTPS-only forwarding and redirect enabled

### ❌ Gaps
- No private endpoints for Cosmos DB or Redis Cache — both are reachable via public endpoints
- No customer-managed key encryption for Cosmos DB or storage accounts
- `azurerm_key_vault` `network_acls.default_action = "Allow"` — Key Vault itself is publicly accessible; should be `"Deny"` with private endpoint

---

## Cost Optimization

### ✅ Compliant
- `azurerm_cosmosdb_sql_database.game` uses `autoscale_settings { max_throughput = 4000 }` — avoids over-provisioning fixed RUs

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `azurerm_redis_cache` SKU and capacity not assessed for right-sizing; no eviction-policy configuration observed
- Azure Front Door is gated on `var.enable_front_door`; no cost modelling for CDN transfer charges

---

## Operational Excellence

### ✅ Compliant
- `azurerm_application_insights` workspace-based, linked to `azurerm_log_analytics_workspace`
- Diagnostic settings cover AKS (`kube-apiserver`, `kube-controller-manager`, `kube-scheduler`, `kube-audit`, `cluster-autoscaler`), Cosmos DB, and Redis
- `azurerm_monitor_action_group.ops` wired to metric alerts on Cosmos RU consumption (>80%) and Redis memory (>85%)
- `azurerm_monitor_metric_alert` defined for `NormalizedRUConsumption` and `usedmemorypercentage`
- Consistent tagging via `local.tags` across all resources

### ❌ Gaps
- _(none — all 5 checks pass)_

---

## Performance Efficiency

### ✅ Compliant
- Cosmos DB containers use consistent indexing policies; composite index on `leaderboard` container (`/gameMode ASC`, `/score DESC`) optimises leaderboard queries
- `game-sessions` container has `default_ttl = 86400` — expired sessions automatically purged, reducing RU overhead
- Web PubSub (`web-pubsub.tf`) handles real-time player-to-player messaging without polling
- Event Hubs (`event-hubs.tf`) fan-out for game analytics decouples ingestion from processing

### ❌ Gaps
- _(none — all 4 checks pass)_

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Cosmos DB public network access | Set `public_network_access_enabled = false` and `is_virtual_network_filter_enabled = true`; add private endpoint | [ ] |
| High | Key Vault public access | Change `network_acls.default_action` to `"Deny"` and add private endpoint | [ ] |
| Medium | No private endpoint for Redis | Add `azurerm_private_endpoint` for `azurerm_redis_cache.main` | [ ] |
| Medium | No CMK encryption | Add customer-managed key for Cosmos DB and storage accounts | [ ] |
| Medium | AKS zone redundancy | Add `zones = ["1","2","3"]` to default and user node pools | [ ] |
| Low | Redis eviction policy | Set `redis_configuration.maxmemory_policy` appropriate for session/leaderboard data | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~71% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

Full multi-file implementation: `networking.tf`, `cosmos-db.tf`, `key-vault.tf`, `front-door.tf`, `monitoring.tf`, `redis.tf`, `event-hubs.tf`, `web-pubsub.tf`, `api-management.tf`, `game-servers.tf`, `storage.tf`. Azure Front Door and APIM are conditionally enabled via `var.enable_front_door` and `var.enable_api_management` — ensure these are `true` in production. `main.tf` contains only provider/version blocks; all resources are split across topic files.
