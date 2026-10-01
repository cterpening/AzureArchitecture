# CAF Assessment — ETL with Data Factory and Synapse

**Last assessed:** 2026-10-02
**Pattern:** `data/etl-data-factory-synapse/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ❌ Gaps | 2/6 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ✅ Compliant | 4/5 |

**Overall:** ⚠️ Partial — 13/24 checks passed (~60%)

---

## Reliability

### ✅ Compliant
- Synapse Spark pool with autoscale (3→5 nodes) and auto-pause (15 min) configured
- System-assigned managed identities on ADF and Synapse
- Diagnostic settings on both ADF and Synapse

### ❌ Gaps
- Hardcoded SQL admin password — credential exposed in state file
- No private endpoints — data movement traverses public network

---

## Security

### ✅ Compliant
- System-assigned managed identities on ADF and Synapse
- Diagnostic settings on both ADF and Synapse resources

### ❌ Gaps
- Hardcoded SQL admin password (critical credential exposure)
- No `azurerm_private_endpoint` for Synapse, ADLS Gen2, or ADF
- No managed VNet or managed private endpoints
- No ADF-Synapse linked service with managed identity in Terraform

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No dedicated SQL pool auto-pause (only Spark pool has auto-pause)
- No guidance on Spark pool node size right-sizing

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on both ADF and Synapse forwarded to Log Analytics
- Autoscale and auto-pause on Spark pool reduce operational overhead
- System-assigned MIs eliminate credential rotation
- CAF-consistent tags applied

### ❌ Gaps
- No alert rule for pipeline failures or Spark job errors

---

## Performance Efficiency

### ✅ Compliant
- Synapse Spark pool autoscale (3→5) adapts to ETL workload volume
- Auto-pause 15 min eliminates idle compute cost
- Diagnostic telemetry supports pipeline performance tuning
- ADF + Synapse co-deployment minimizes data movement latency

### ❌ Gaps
- No managed VNet — copy activities use shared integration runtime

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Hardcoded SQL admin password | Replace with `random_password` + `azurerm_key_vault_secret`; reference in Synapse resource |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No managed VNet + private endpoints | Enable `managed_virtual_network_enabled = true`; add managed private endpoints for ADF and Synapse |
| Low | ADF-Synapse linked service missing | Add `azurerm_data_factory_linked_service_synapse_analytics` with managed identity auth |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% | Initial assessment. |
