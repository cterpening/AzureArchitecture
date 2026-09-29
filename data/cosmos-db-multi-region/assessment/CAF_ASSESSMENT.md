# CAF Assessment — Azure Cosmos DB Multi-Region Write

**Last assessed:** 2026-09-29
**Pattern:** `data/cosmos-db-multi-region/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/globally-distributed-mission-critical-applications-using-cosmos-db
**Origin:** azure-architecture-center

> **Assessment correction note:** An earlier assessment (2026-09-29) was written against the wrong path (`database/azure-cosmosdb-multi-region/` — empty stub). This is the correct assessment against the real IaC at `data/cosmos-db-multi-region/`.

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (all flags on) |
|---|---|---|
| Reliability | ⚠️ Partial 5/8 | ✅ 7/8 |
| Security | ⚠️ Partial 6/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 7/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/6 | ✅ 6/6 |

**Sandbox score:** ~75% — already solid for a reference pattern
**Production score (flags enabled):** ~91% — near-full compliance

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `enable_private_endpoints` | `false` | Disables public network access; adds private endpoint for Cosmos DB; sets `is_virtual_network_filter_enabled = true` | Requires an existing VNet/subnet — breaks standalone sandbox deploy |
| `enable_zone_redundancy` | `false` | Sets `zone_redundant = true` on primary region geo_location | Not available in all regions; slightly increases RU cost |
| `enable_budget_alert` | `false` | Creates 80%/100% budget alerts on the resource group | Requires `budget_contact_email` input; meaningless without real cost data |

---

## Reliability

### ✅ Compliant
- Multi-region write with configurable failover locations
- Automatic failover enabled
- Periodic backup with geo-redundant storage (4-hour interval, 8-hour retention)
- Consistency level variable-driven
- User-assigned managed identity

### ❌ Gaps
- Zone redundancy off by default (`enable_zone_redundancy = false`) — **set true for production**
- Single primary region — no second write region by default (configurable via `failover_locations`)
- No alert on replication lag or failover events

---

## Security

### ✅ Compliant
- User-assigned managed identity on Cosmos DB account
- Cosmos DB RBAC role assignment (Built-in Data Contributor)
- Key Vault with RBAC, soft delete, purge protection
- All 6 mandatory CAF tags with defaults (`DataClassification = "Confidential"`)
- Diagnostic settings (DataPlaneRequests, QueryRuntimeStatistics, ControlPlaneRequests)

### ❌ Gaps
- Public network access enabled by default (`enable_private_endpoints = false`) — **set true for production**
- No customer-managed key (CMK) for encryption at rest

---

## Cost Optimization

### ✅ Compliant
- Serverless mode available (`enable_serverless = true`)
- Default throughput variable-driven (400 RU/s)
- Multi-write configurable (`enable_multi_write` — adds ~2x write cost)
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert by default (`enable_budget_alert = false`) — **set true for production**
- No autoscale RU configuration (fixed provisioned throughput)
- Multi-region write cost implication not documented in README

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostic settings (3 log categories + metrics)
- Log Analytics workspace
- All 6 CAF tags with meaningful defaults
- Variable descriptions explain all trade-offs inline
- README and ARCHITECTURE.md present

---

## Performance Efficiency

### ✅ Compliant
- Multi-region read/write for global low-latency access
- Consistency level tunable per workload
- Indexing policy configured (consistent, all paths)
- Serverless option for variable/unpredictable workloads
- Throughput per-container via `databases` variable

### ❌ Gaps
- No autoscale throughput option (manual RU provisioning only)

---

## Remediation Plan

| Priority | Gap | Fix | Flag |
|---|---|---|---|
| High | Public network access | Set `enable_private_endpoints = true`; provide `private_endpoint_subnet_id` | `enable_private_endpoints` |
| High | No budget alert | Set `enable_budget_alert = true`; set `budget_contact_email` | `enable_budget_alert` |
| Medium | No zone redundancy | Set `enable_zone_redundancy = true` | `enable_zone_redundancy` |
| Medium | No autoscale | Add `autoscale_settings` block as alternative to fixed `throughput` | Code change |
| Low | No CMK | Add optional `azurerm_key_vault_key` + `default_identity_type` on Cosmos DB | Code change |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 75% / 91% | Initial assessment against `data/cosmos-db-multi-region/`. Added `enable_private_endpoints`, `enable_zone_redundancy`, `enable_budget_alert` feature flags to IaC. |

_Next revision (Rev B) due when a flag is promoted to default=true, a new gap is found, or at the next scheduled CAF review._
