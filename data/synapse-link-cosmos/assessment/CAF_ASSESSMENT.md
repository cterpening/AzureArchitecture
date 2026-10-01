# CAF Assessment — Synapse Link for Cosmos DB

**Last assessed:** 2026-10-02
**Pattern:** `data/synapse-link-cosmos/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 |
| Security | ❌ Gaps | 1/6 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ⚠️ Partial | 3/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 9/24 checks passed (~55%)

---

## Reliability

### ✅ Compliant
- Cosmos DB analytical storage with infinite TTL — no data expiry on analytical tier
- ADLS Gen2 attached to Synapse workspace for durable storage

### ❌ Gaps
- Hardcoded SQL admin password — credential exposed in state file
- Synapse diagnostic settings absent — workspace health not observable
- No private endpoints — data plane connections traverse public network

---

## Security

### ✅ Compliant
- System-assigned managed identity on Synapse and Cosmos DB

### ❌ Gaps
- Hardcoded SQL admin password (critical credential exposure)
- No `azurerm_monitor_diagnostic_setting` for Synapse workspace
- No `azurerm_private_endpoint` for Synapse, Cosmos DB, or ADLS Gen2
- No managed VNet on Synapse workspace
- Public network access not restricted on Cosmos DB or Synapse

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- Infinite analytical TTL on Cosmos DB — unbounded analytical storage cost risk
- No Synapse Spark pool auto-pause for idle periods

---

## Operational Excellence

### ✅ Compliant
- System-assigned managed identities on Synapse and Cosmos DB
- ADLS Gen2 attached to Synapse for structured workspace storage
- CAF-consistent tags applied

### ❌ Gaps
- No `azurerm_monitor_diagnostic_setting` for Synapse workspace — pipeline failures invisible
- No alert rules for Cosmos DB throttling or Synapse job errors

---

## Performance Efficiency

### ✅ Compliant
- Cosmos DB analytical storage with infinite TTL decouples OLAP from OLTP
- ADLS Gen2 provides high-throughput storage for Synapse Spark workloads
- System-assigned MI enables optimized data access

### ❌ Gaps
- No managed VNet — Synapse copy activities routed through shared runtime
- No private endpoints — analytical query latency affected by public routing

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Hardcoded SQL admin password | Replace with `random_password` + `azurerm_key_vault_secret`; reference in Synapse workspace resource |
| High | No Synapse diagnostic settings | Add `azurerm_monitor_diagnostic_setting` for Synapse workspace targeting LAW |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No managed VNet + private endpoints | Set `managed_virtual_network_enabled = true`; add private endpoints for Cosmos DB and ADLS Gen2 |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~55% | Initial assessment. |
