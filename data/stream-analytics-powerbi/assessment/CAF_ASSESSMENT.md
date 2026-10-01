# CAF Assessment — Stream Analytics with Power BI

**Last assessed:** 2026-10-02
**Pattern:** `data/stream-analytics-powerbi/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ❌ Gaps | 2/6 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 12/24 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- Full pipeline with tumbling window aggregation defined end-to-end
- Dedicated consumer group for Stream Analytics isolates read position
- Listen-only SAS rule scoped to Stream Analytics input

### ❌ Gaps
- Outputs to blob storage instead of Power BI — pattern name mismatch undermines reliability intent
- No private endpoints — Event Hubs and storage accessible from public internet

---

## Security

### ✅ Compliant
- Dedicated consumer group isolates Stream Analytics from other consumers
- Diagnostic settings (Execution + Authoring categories) forwarded to Log Analytics

### ❌ Gaps
- Shared access keys used for Event Hub input and storage output — no managed identity
- No RBAC role assignments for Stream Analytics identity to Event Hubs or storage
- No `azurerm_private_endpoint` for Event Hubs or storage
- No network rule set restricting Event Hubs public access

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- Streaming Unit count not parameterized for right-sizing
- No guidance on windowing query cost vs. SU allocation

---

## Operational Excellence

### ✅ Compliant
- Tumbling window aggregation provides structured real-time analytics pattern
- Diagnostic settings with Execution + Authoring categories for pipeline observability
- Dedicated consumer group prevents consumer group interference
- CAF-consistent tags applied

### ❌ Gaps
- No alert rule for watermark delay or SU utilization thresholds

---

## Performance Efficiency

### ✅ Compliant
- Tumbling window aggregation reduces output cardinality for downstream consumers
- Dedicated consumer group prevents throughput contention with other readers
- Diagnostic telemetry supports query performance tuning

### ❌ Gaps
- SAS key connections add overhead vs. managed identity authentication
- No private endpoint — Event Hubs input latency not optimized for VNet-local jobs

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | SAS key connections | Replace SAS keys with managed identity; add `azurerm_role_assignment` for `Azure Event Hubs Data Receiver` and `Storage Blob Data Contributor` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No private endpoints | Add `azurerm_private_endpoint` for Event Hubs namespace + storage account |
| Low | Output is blob not Power BI | Add `azurerm_stream_analytics_output_powerbi` if real-time dashboard is the intended pattern |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. |
