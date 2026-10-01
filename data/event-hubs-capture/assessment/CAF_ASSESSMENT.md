# CAF Assessment — Event Hubs Capture

**Last assessed:** 2026-10-02
**Pattern:** `data/event-hubs-capture/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 |
| Security | ⚠️ Partial | 2/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 2/4 |

**Overall:** ⚠️ Partial — 12/22 checks passed (~60%)

---

## Reliability

### ✅ Compliant
- Native Avro capture to ADLS Gen2 — durable event archive without consumer dependency
- System-assigned managed identity for capture authentication
- Diagnostic settings (ArchiveLogs, OperationalLogs, AllMetrics) forwarded to Log Analytics
- ADLS Gen2 provides zone-redundant storage for captured events

### ❌ Gaps
- No auto-inflate for throughput units — namespace cannot scale under ingestion spikes

---

## Security

### ✅ Compliant
- System-assigned managed identity used for capture to ADLS Gen2
- Diagnostic settings provide full operational audit trail

### ❌ Gaps
- No `azurerm_private_endpoint` for Event Hubs namespace
- No `azurerm_private_endpoint` for ADLS Gen2 storage
- No network rule set restricting public access to Event Hubs namespace

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No auto-inflate — throughput units over-provisioned for variable ingestion
- No capture interval tuning guidance for file size optimization

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostic categories (ArchiveLogs, OperationalLogs, AllMetrics)
- System-assigned MI eliminates capture credential rotation
- Native Avro capture simplifies downstream schema evolution
- CAF-consistent tags applied

### ❌ Gaps
- No alert rule for capture failures or consumer group lag

---

## Performance Efficiency

### ✅ Compliant
- Native Avro capture writes directly to ADLS Gen2 with minimal overhead
- System-assigned MI enables optimized managed identity data path to storage

### ❌ Gaps
- No `auto_inflate_enabled = true` + `max_throughput_units` — cannot handle ingestion bursts
- No guidance on capture interval and file size thresholds for downstream processing

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No private endpoints | Add `azurerm_private_endpoint` for Event Hubs namespace + ADLS Gen2 `dfs` sub-resource |
| Low | No auto-inflate | Add `auto_inflate_enabled = true` and `max_throughput_units` variable to namespace |
| Low | Capture interval not tuned | Set `capture_time_window` and `capture_size_limit` on Event Hub capture block |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% | Initial assessment. |
