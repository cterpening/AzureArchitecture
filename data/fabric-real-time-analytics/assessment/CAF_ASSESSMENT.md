# CAF Assessment — Fabric Real-Time Analytics

**Last assessed:** 2026-10-02
**Pattern:** `data/fabric-real-time-analytics/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ❌ Gaps | 2/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 12/23 checks passed (~60%)

---

## Reliability

### ✅ Compliant
- Microsoft Fabric F2 capacity provisioned via ARM template
- ADLS Gen2 OneLake landing zone for durable real-time event storage
- Event Hubs for reliable real-time event ingestion

### ❌ Gaps
- Fabric ARM template has empty `administrator_members` list — no admin can manage capacity
- No private endpoints for Event Hubs or ADLS Gen2

---

## Security

### ✅ Compliant
- Full diagnostic logging forwarded to Log Analytics Workspace
- ADLS Gen2 provides RBAC-controlled OneLake storage

### ❌ Gaps
- Empty `administrator_members` in ARM template — Fabric capacity unmanageable post-deploy
- No `azurerm_private_endpoint` for Event Hubs namespace
- No `azurerm_private_endpoint` for ADLS Gen2 storage
- No network rule set restricting access to Event Hubs namespace

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No Fabric capacity pause/resume automation for non-production environments
- No throughput unit cap on Event Hubs auto-inflate

---

## Operational Excellence

### ✅ Compliant
- Full diagnostic logging across all components
- ADLS Gen2 OneLake provides structured real-time landing zone
- Event Hubs consumer groups isolate real-time processing consumers
- CAF-consistent tags applied

### ❌ Gaps
- ARM template `administrator_members` empty — Fabric capacity cannot be managed post-deployment

---

## Performance Efficiency

### ✅ Compliant
- Fabric F2 capacity provides dedicated compute for real-time analytics
- Event Hubs provides high-throughput, low-latency event ingestion
- ADLS Gen2 OneLake enables high-throughput streaming writes

### ❌ Gaps
- No auto-inflate on Event Hubs — namespace cannot scale with streaming spikes
- No guidance on Fabric KQL database partition key for real-time queries

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Empty `administrator_members` | Populate `administrator_members` in ARM template parameters with admin principal IDs |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No private endpoints | Add `azurerm_private_endpoint` for Event Hubs namespace + ADLS Gen2 |
| Medium | No auto-inflate | Add `auto_inflate_enabled = true` + `max_throughput_units` on Event Hubs namespace |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% | Initial assessment. |
