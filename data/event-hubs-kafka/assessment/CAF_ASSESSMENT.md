# CAF Assessment — Event Hubs Kafka

**Last assessed:** 2026-10-02
**Pattern:** `data/event-hubs-kafka/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 |
| Security | ⚠️ Partial | 2/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ✅ Compliant | 4/5 |

**Overall:** ⚠️ Partial — 14/23 checks passed (~65%)

---

## Reliability

### ✅ Compliant
- Schema Registry group for Avro schema validation — prevents schema drift failures
- Auto-inflate for elastic throughput unit scaling under load
- Avro capture to blob storage for durable event archival
- Diagnostic settings forwarded to Log Analytics Workspace

### ❌ Gaps
- No private endpoints — namespace accessible from public internet

---

## Security

### ✅ Compliant
- Schema Registry enforces schema contracts on producers
- Diagnostic settings provide operational audit trail

### ❌ Gaps
- No `azurerm_private_endpoint` for Event Hubs namespace
- Public access not restricted — no network rule set with `default_action = Deny`
- No IP filter rules restricting access to known producer/consumer CIDRs

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- Auto-inflate max throughput units not capped — unbounded scaling cost risk
- No guidance on Event Hubs partition count right-sizing

---

## Operational Excellence

### ✅ Compliant
- Schema Registry with Avro group enforces producer schema governance
- Auto-inflate simplifies capacity management during traffic spikes
- Avro capture to blob provides audit-ready event archive
- CAF-consistent tags applied

### ❌ Gaps
- No alert rule for consumer group lag or throttled requests

---

## Performance Efficiency

### ✅ Compliant
- Auto-inflate for elastic throughput units — scales with Kafka producer volume
- Schema Registry Avro validation reduces deserialization overhead
- Avro capture offloads archival to blob without impacting consumer latency
- Dedicated consumer group isolates capture throughput from processing consumers

### ❌ Gaps
- No private endpoint — network latency not optimized for high-throughput producers

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No private endpoint | Add `azurerm_private_endpoint` for Event Hubs namespace + IP filter rules |
| Low | Public access open | Set `network_rulesets { default_action = "Deny" }` on Event Hubs namespace |
| Low | Auto-inflate uncapped | Set explicit `maximum_throughput_units` to bound scaling cost |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~65% | Initial assessment. |
