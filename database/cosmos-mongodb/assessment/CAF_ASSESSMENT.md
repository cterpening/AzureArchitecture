# CAF Assessment — database/cosmos-mongodb

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/cosmos-db/mongodb/introduction

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ⚠️ Partial | No private endpoint; public access not disabled |
| Reliability | ⚠️ Partial | Single geo_location only; no multi-region failover |
| Operational Excellence | ✅ Pass | Diagnostic settings allLogs + metrics; full CAF tags |
| Performance Efficiency | ✅ Pass | Session consistency; SystemAssigned MI |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **⚠️ Partial** | **~55%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- SystemAssigned Managed Identity provisioned
- Full CAF tag set applied
- Diagnostic settings configured with allLogs + metrics

#### ❌ Gaps
- No private endpoint configured — account accessible over public network
- `public_network_access_enabled` not set to `false`
- No IP range filter (`ip_range_filter`) or virtual network filter applied
- No Key Vault integration for connection string secret management

---

### 2. Reliability

#### ✅ Passing
- Session consistency provides a balance of performance and data freshness
- SystemAssigned MI reduces dependency on stored credentials

#### ❌ Gaps
- Single `geo_location` block — no secondary region configured for multi-region failover
- Automatic failover cannot activate without a secondary `geo_location`
- No `enable_automatic_failover=true` confirmed with secondary region

---

### 3. Operational Excellence

#### ✅ Passing
- Diagnostic settings configured with allLogs + metrics categories
- Full CAF tag set applied for resource tracking
- Standard naming and module structure followed

#### ❌ Gaps
- No metric alerts defined for RU consumption, throttling, or replication lag
- No connection string stored in Key Vault for application rotation workflows

---

### 4. Performance Efficiency

#### ✅ Passing
- Session consistency balances latency and read-after-write guarantees
- Cosmos DB MongoDB API supports automatic scaling of throughput

#### ❌ Gaps
- No secondary `geo_location` for read offloading from geographically distributed clients
- Throughput (RU/s) not parameterized — may be over- or under-provisioned

---

### 5. Cost Optimization

#### ✅ Passing
- Serverless or provisioned throughput model selectable per use case

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- Single-region Cosmos DB misses multi-region write pricing implications — review before adding regions

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🟠 High | Add `azurerm_private_endpoint` + `azurerm_private_dns_zone` for Cosmos DB MongoDB API | Networking Team | 2026-10-30 |
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |
| 🟡 Medium | Add secondary `geo_location` block and enable automatic failover for multi-region resilience | Platform Team | 2026-11-13 |
| 🟢 Low | Set `ip_range_filter` or `virtual_network_filter_enabled=true` to restrict public access | Networking Team | 2026-11-27 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment |
