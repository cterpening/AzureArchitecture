# CAF Assessment — Azure Search

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/azure-search/`
**Source:** https://learn.microsoft.com/en-us/azure/search/search-what-is-azure-search
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 16/28 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on Search service
- Diagnostic settings routing to Log Analytics
- Standard SKU supports partition and replica scaling

### ❌ Gaps
- No VNet or private endpoint — Search service publicly reachable
- No replica count configured (single replica — no HA SLA)
- No data source storage account or Key Vault deployed

---

## Security

### ✅ Compliant
- System-assigned managed identity enabled
- Diagnostic settings (allLogs + AllMetrics) to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoint
- Public network access not explicitly disabled
- No data source storage or Key Vault (no secure data pipeline)
- No RBAC role assignments to downstream consumer identities
- API key access not disabled (managed identity RBAC not enforced)

---

## Cost Optimization

### ✅ Compliant
- Standard SKU (S1) configured — right-sized for general search
- Log Analytics on PerGB2018
- Minimal resource footprint

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No replica/partition count bounds — costs can scale unexpectedly

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Search service to Log Analytics
- All 6 CAF tags present
- System-assigned identity with RBAC approach

### ❌ Gaps
- No monitor alert rules for search throttling or query latency

---

## Performance Efficiency

### ✅ Compliant
- Standard SKU supports semantic ranking and full-text search
- System-assigned identity enables passwordless data source access
- Partition and replica scaling available

### ❌ Gaps
- No replica count variable (defaults to 1 — no HA)
- No partition count variable for index capacity
- No storage account data source configured

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No HA replica | Add `replica_count = 2` variable default (minimum for SLA) |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No network isolation | Add VNet, subnet, private endpoint; set `public_network_access_enabled = false` |
| Medium | No data source | Add `azurerm_storage_account` for indexer data source; wire RBAC with managed identity |
| Low | No alerting | Add `azurerm_monitor_metric_alert` for throttling and query latency |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. Minimal standalone pattern — needs replica HA, network isolation, and a data source to be production-ready. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Single-replica Search has no SLA — `replica_count = 2` is the minimum for Microsoft SLA coverage.
- This pattern overlaps with `ai-ml/ai-search-semantic` (which adds semantic ranking). Consider consolidating or clearly differentiating the two patterns.
