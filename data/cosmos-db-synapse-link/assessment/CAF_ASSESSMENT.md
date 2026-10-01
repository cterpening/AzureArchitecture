# CAF Assessment — Cosmos DB Synapse Link

**Last assessed:** 2026-10-02
**Pattern:** `data/cosmos-db-synapse-link/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ⚠️ Partial | 2/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ⚠️ Partial | 3/5 |
| Performance Efficiency | ✅ Compliant | 4/5 |

**Overall:** ⚠️ Partial — 12/23 checks passed (~63%)

---

## Reliability

### ✅ Compliant
- Cosmos DB analytical storage enabled for HTAP workloads
- Analytical TTL configured to separate hot/cold data lifecycle
- System-assigned managed identity on all three main resources

### ❌ Gaps
- No private endpoints for Cosmos DB or ADLS Gen2 — data plane exposed
- No backup policy defined beyond Cosmos DB defaults

---

## Security

### ✅ Compliant
- System-assigned managed identity on Cosmos DB, Synapse, and ADLS Gen2
- Synapse managed VNet enabled

### ❌ Gaps
- No `azurerm_private_endpoint` for Cosmos DB account
- No `azurerm_private_endpoint` for ADLS Gen2 storage
- No IP firewall rules on Cosmos DB account

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No auto-pause on Synapse Spark pools for idle periods
- Analytical store TTL not set — unbounded storage cost risk

---

## Operational Excellence

### ✅ Compliant
- Cosmos DB diagnostic settings forwarded to Log Analytics Workspace
- System-assigned managed identities across all main resources
- CAF-consistent tags applied

### ❌ Gaps
- No `azurerm_monitor_diagnostic_setting` for Synapse workspace
- No alert rules for Cosmos DB throttling or Synapse job failures

---

## Performance Efficiency

### ✅ Compliant
- Cosmos DB analytical store decouples OLAP queries from transactional workload
- HTAP TTL enables time-partitioned analytical queries
- Synapse managed VNet enables optimized private data movement
- ADLS Gen2 provides high-throughput storage for Synapse Spark

### ❌ Gaps
- No guidance on Synapse Spark pool sizing for analytical workload volume

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No Synapse diagnostic settings | Add `azurerm_monitor_diagnostic_setting` for Synapse workspace targeting LAW |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No private endpoint for Cosmos DB | Add `azurerm_private_endpoint` + private DNS zone for Cosmos DB |
| Medium | No private endpoint for ADLS Gen2 | Add `azurerm_private_endpoint` for storage account `dfs` sub-resource |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% | Initial assessment. |
