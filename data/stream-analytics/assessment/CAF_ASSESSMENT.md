# CAF Assessment — Stream Analytics

**Last assessed:** 2026-10-02
**Pattern:** `data/stream-analytics/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ❌ Gaps | 1/5 |
| Security | ❌ Gaps | 1/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ⚠️ Partial | 3/5 |
| Performance Efficiency | ❌ Gaps | 1/4 |

**Overall:** ⚠️ Partial — 6/22 checks passed (~42%)

---

## Reliability

### ✅ Compliant
- Out-of-order and error handling policies configured

### ❌ Gaps
- Stream Analytics job is a stub — no inputs or outputs defined; pass-through query only
- UAI declared but not attached to the Stream Analytics job via `identity` block
- No event input configured — job cannot consume from any source
- No output configured — processed data has no destination

---

## Security

### ✅ Compliant
- UAI provisioned (though not attached to job)

### ❌ Gaps
- UAI not attached to Stream Analytics job — job runs without managed identity
- No `azurerm_stream_analytics_stream_input_eventhub` with managed identity auth
- No RBAC role assignments for UAI to Event Hubs or storage
- No private endpoints for input/output resources

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- Streaming Unit count not parameterized — cannot right-size for workload
- No guidance on compatibility level selection for cost-optimal query execution

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings with allLogs + AllMetrics forwarded to Log Analytics
- Out-of-order policy configured for late-arriving event handling
- CAF-consistent tags applied

### ❌ Gaps
- No alert rule for input/output watermark delay or SU utilization
- Job inputs and outputs not defined — pipeline cannot be monitored end-to-end

---

## Performance Efficiency

### ✅ Compliant
- Error handling policies reduce job termination on bad events

### ❌ Gaps
- No inputs/outputs defined — streaming performance cannot be assessed
- UAI not attached — job cannot use managed identity for optimized data access
- No Streaming Unit guidance for query parallelism tuning

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No inputs defined | Add `azurerm_stream_analytics_stream_input_eventhub` with dedicated consumer group |
| High | No outputs defined | Add `azurerm_stream_analytics_output_blob` or `azurerm_stream_analytics_output_powerbi` |
| High | UAI not attached | Add `identity { type = "UserAssigned"; identity_ids = [azurerm_user_assigned_identity.uai.id] }` to job |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~42% | Initial assessment. |
