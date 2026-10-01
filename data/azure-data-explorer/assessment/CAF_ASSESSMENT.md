# CAF Assessment — Azure Data Explorer

**Last assessed:** 2026-10-02
**Pattern:** `data/azure-data-explorer/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/4 |
| Security | ⚠️ Partial | 2/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 3/4 |
| Performance Efficiency | ⚠️ Partial | 2/4 |

**Overall:** ⚠️ Partial — 9/20 checks passed (~55%)

---

## Reliability

### ✅ Compliant
- Hot cache retention 7 days + soft delete 30 days configured
- System-assigned managed identity provisioned

### ❌ Gaps
- Fixed Dev SKU with no autoscale — cluster cannot scale with ingestion load
- No VNet injection or private connectivity; outage risk if public endpoint disrupted

---

## Security

### ✅ Compliant
- System-assigned managed identity for service authentication
- Diagnostic settings with allLogs forwarded to Log Analytics Workspace

### ❌ Gaps
- No `azurerm_private_endpoint` for Kusto cluster
- No customer-managed key (CMK) via `key_vault_properties`
- Public network access not restricted

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- Dev SKU has no auto-stop capability for idle periods
- No guidance on capacity scheduling for batch ingestion workloads

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings with allLogs to Log Analytics Workspace
- System-assigned managed identity eliminates credential rotation
- CAF-consistent tags applied

### ❌ Gaps
- No alert rules for ingestion failures or query throttling

---

## Performance Efficiency

### ✅ Compliant
- Hot cache 7 days reduces cold read latency for recent data
- Diagnostic telemetry enables query performance analysis

### ❌ Gaps
- No autoscale via `optimistic_concurrency` or min/max capacity configuration
- Dev SKU not appropriate for production throughput requirements

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| High | No autoscale | Add optimistic concurrency or configure `minimum_instances`/`maximum_instances` capacity block |
| Medium | No private endpoint | Add `azurerm_private_endpoint` for Kusto cluster; add private DNS zone |
| Medium | No CMK | Add `key_vault_properties` block referencing Key Vault key |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~55% | Initial assessment. |
