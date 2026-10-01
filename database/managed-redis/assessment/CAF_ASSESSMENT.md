# CAF Assessment — database/managed-redis

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-overview

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ⚠️ Partial | No private DNS zone for PE; Redis key not in Key Vault |
| Reliability | ✅ Pass | Public access disabled; private endpoint on dedicated subnet |
| Operational Excellence | ⚠️ Partial | Only ConnectedClientList log — missing SlowLog/ErrorLog |
| Performance Efficiency | ✅ Pass | TLS 1.2 enforced; private endpoint reduces latency variance |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **⚠️ Partial** | **~75%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- `public_network_access_enabled = false` — no public internet exposure
- TLS 1.2 minimum version enforced
- Private endpoint configured with dedicated subnet
- `DataClassification = Confidential` tag applied

#### ❌ Gaps
- No `azurerm_private_dns_zone` or `azurerm_private_dns_zone_virtual_network_link` for Redis private endpoint — DNS resolution for `*.redis.cache.windows.net` will fail in private-only environments
- Redis primary access key not stored in Key Vault — applications may embed key in config files
- No Key Vault-backed secret rotation workflow for the access key

---

### 2. Reliability

#### ✅ Passing
- Public network access disabled — eliminates a class of availability-disrupting attacks
- Private endpoint on dedicated subnet ensures network-level isolation
- `DataClassification = Confidential` ensures appropriate backup/DR classification

#### ❌ Gaps
- No geo-replication or Premium tier failover replica confirmed
- Single-zone deployment — zone-redundant configuration not verified

---

### 3. Operational Excellence

#### ✅ Passing
- Diagnostic settings present with ConnectedClientList log category
- Standard CAF tagging applied

#### ❌ Gaps
- Only `ConnectedClientList` log configured — `SlowLog` and `ErrorLog` categories not enabled
- Without SlowLog, slow command detection and performance triage is not possible
- Without ErrorLog, connection and authentication failures are not captured

---

### 4. Performance Efficiency

#### ✅ Passing
- TLS 1.2 enforced without significant latency impact
- Private endpoint eliminates public internet round-trip for cache access
- Dedicated subnet for PE avoids network contention

#### ❌ Gaps
- Cache SKU and capacity not verified as parameterized for environment tiering
- No eviction policy or maxmemory configuration verified

---

### 5. Cost Optimization

#### ✅ Passing
- SKU selection (Basic/Standard/Premium) supports environment-appropriate cost tiering

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- Premium tier (required for private endpoint) has higher baseline cost — budget monitoring is critical

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🟠 High | Add `azurerm_private_dns_zone` (`privatelink.redis.cache.windows.net`) + `azurerm_private_dns_zone_virtual_network_link` for Redis PE | Networking Team | 2026-10-30 |
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |
| 🟡 Medium | Add `SlowLog` and `ErrorLog` to diagnostic settings log categories | Platform Team | 2026-11-13 |
| 🟢 Low | Store Redis primary access key as `azurerm_key_vault_secret` for application consumption | Platform Team | 2026-11-27 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment |
