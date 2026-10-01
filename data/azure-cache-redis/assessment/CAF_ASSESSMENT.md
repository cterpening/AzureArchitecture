# CAF Assessment — Azure Cache for Redis

**Last assessed:** 2026-10-02
**Pattern:** `data/azure-cache-redis/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ⚠️ Partial | 3/6 |
| Cost Optimization | ❌ Gaps | 1/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 2/4 |

**Overall:** ⚠️ Partial — 13/23 checks passed (~67%)

---

## Reliability

### ✅ Compliant
- Premium Redis tier with geo-replication and linked server for geo-DR pattern
- Multi-zone (zone-redundant) deployment enabled on Redis
- Redis data persistence (RDB/AOF) configured on Premium tier

### ❌ Gaps
- No `azurerm_private_endpoint` for Redis or Key Vault — traffic crosses public internet
- App Service has no autoscale setting; single-instance deployment risks availability under load

---

## Security

### ✅ Compliant
- TLS 1.2 enforced; non-SSL port disabled on Redis
- Key Vault RBAC model used; App Service uses managed identity for Key Vault access
- Application Insights wired to App Service for runtime telemetry

### ❌ Gaps
- Redis connection string stored as plain `app_setting` value — must be a Key Vault reference
- No `azurerm_private_endpoint` on App Service, Redis, or Key Vault
- No virtual network integration for App Service

---

## Cost Optimization

### ✅ Compliant
- Premium Redis SKU right-sized for geo-replication workload

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No autoscale on App Service Plan — over-provisioned for variable traffic

---

## Operational Excellence

### ✅ Compliant
- Application Insights connected to App Service
- Managed identity eliminates credential rotation for App Service
- CAF-consistent resource naming and tagging applied
- Redis linked server documents active-passive geo-DR failover pattern

### ❌ Gaps
- No alert rule for Redis evicted keys or memory pressure metrics

---

## Performance Efficiency

### ✅ Compliant
- Premium Redis with in-memory cache reduces database round-trips
- Geo-replication places cache replica close to read-heavy regions

### ❌ Gaps
- No `azurerm_monitor_autoscale_setting` on App Service Plan
- No cache warm-up or TTL guidance in pattern

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No private endpoints on Redis + Key Vault | Add `azurerm_private_endpoint` for both; add `azurerm_private_dns_zone` records |
| High | Redis connection string in plain `app_setting` | Move to Key Vault secret; reference via `@Microsoft.KeyVault(...)` app setting |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No App Service autoscale | Add `azurerm_monitor_autoscale_setting` on App Service Plan (min 1, max 3) |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~67% | Initial assessment. |
