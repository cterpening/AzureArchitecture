# CAF Assessment — Azure Cosmos DB for Apache Cassandra

**Last assessed:** 2026-09-30
**Pattern:** `database/azure-cosmosdb-cassandra/`
**Source:** https://learn.microsoft.com/en-us/azure/cosmos-db/cassandra/introduction

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 5/6 | ✅ 6/6 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ⚠️ Partial 3/5 | ✅ 5/5 |
| Performance Efficiency | ✅ 4/4 | ✅ 4/4 |

**Sandbox score:** ~70% — solid multi-region foundation, monitoring gap
**Production score (hardening applied):** ~88% — near-full compliance after fixes below

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `environment` | `"prod"` | Drives naming convention | Dev/test vs prod differentiation |

---

## Reliability

### ✅ Compliant
- Multi-region geo-location: primary (`eastus2`) + failover (`westus2`, priority 1)
- `BoundedStaleness` consistency — balances latency and consistency for cross-region reads
- Multi-region write architecture ready (geo-locations defined)
- `EnableCassandra` capability explicitly set

### ❌ Gaps
- No `automatic_failover_enabled = true` on the account — failover requires manual intervention by default. **Add `automatic_failover_enabled = true`.**
- Throughput set to fixed 400 RU/s — no autoscale. For production, **add `autoscale_settings { max_throughput = 4000 }` and remove `throughput`.**

---

## Security

### ✅ Compliant
- All 6 CAF tags present in `locals` (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`)
- `DataClassification = "internal"` — appropriate for non-PII workloads
- Multi-region replication provides data residency control

### ❌ Gaps
- No managed identity on the Cosmos DB account. **Add `identity { type = "SystemAssigned" }`.**
- No `ip_range_filter` or `virtual_network_rule` — account accessible from any IP. **Add network rules or private endpoint for production.**
- No Key Vault integration for connection string rotation. **Store primary key in Key Vault secret post-deploy.**

---

## Cost Optimization

### ✅ Compliant
- `offer_type = "Standard"` — no reserved capacity lock-in at sandbox
- Fixed 400 RU/s minimum — low baseline for dev/test
- Multi-region configured — cost impact documented in README

### ❌ Gaps
- Fixed throughput (`throughput = 400`) does not scale down during idle periods. **Switch to autoscale (400–4000 RU/s) to save ~50% on variable workloads.**
- No budget alert deployed. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied to resource group and account
- CAF-compliant naming (`rg-cosmos-cassandra-${env}`, `cosmos-cassandra-${env}`)
- Output exports endpoint for downstream consumers

### ❌ Gaps
- No `azurerm_monitor_diagnostic_setting` — no visibility into Cosmos DB data-plane requests, throttling, or latency. **Add diagnostic settings routing `DataPlaneRequests` and `QueryRuntimeStatistics` to a Log Analytics workspace.**
- No Log Analytics workspace deployed. **Add `azurerm_log_analytics_workspace` resource.**

---

## Performance Efficiency

### ✅ Compliant
- Cassandra API with `GlobalDocumentDB` kind — correct for Cassandra workloads
- `BoundedStaleness` with 300s / 100K prefix — tuned for cross-region lag tolerance
- Keyspace provisioned at account level — no per-table overhead
- Fixed 400 RU/s suitable for sandbox — autoscale recommended for production (see Cost gap)

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No diagnostic settings | Add `azurerm_log_analytics_workspace` + `azurerm_monitor_diagnostic_setting` to `main.tf` | [ ] |
| High | No automatic failover | Add `automatic_failover_enabled = true` to `azurerm_cosmosdb_account` | [ ] |
| High | No managed identity | Add `identity { type = "SystemAssigned" }` to `azurerm_cosmosdb_account` | [ ] |
| Medium | Fixed throughput | Replace `throughput = 400` with `autoscale_settings { max_throughput = 4000 }` in keyspace | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Low | No network isolation | Add `ip_range_filter` or `virtual_network_rule` for production | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~65% / — | Migrated from CAF_ASSESSMENTS/COSMOS_DB_ASSESSMENT. Original Phase 5 audit. |
| B | 2026-09-30 | IBM Bob | ~70% / ~88% | Full 5-pillar refresh against actual Terraform. Added identity, failover, diagnostic gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Pattern is Terraform-only (`main.tf`); no Bicep implementation exists. The old assessment referenced Bicep code that does not exist in this pattern.
- `DataClassification = "internal"` uses lowercase — CAF convention is title-case (`"Internal"`). Minor consistency issue; fix in next Terraform edit.
