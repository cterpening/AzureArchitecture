# CAF Assessment — AI Search Semantic

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/ai-search-semantic/`
**Source:** https://learn.microsoft.com/en-us/azure/search/semantic-search-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 4/6 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 18/30 checks passed (~60%)

---

## Reliability

### ✅ Compliant
- System-assigned identity on Search service with RBAC Storage Blob Data Reader role
- User-assigned managed identity created
- Storage containers set to private access

### ❌ Gaps
- No VNet or private endpoints configured for Search service or Storage account
- Diagnostic settings conditional on external variable — monitoring not guaranteed
- No availability zone or replica configuration for Search HA (Basic/Standard SKU dependent)

---

## Security

### ✅ Compliant
- System-assigned managed identity on Search with RBAC role to Storage (no shared keys)
- User-assigned identity created
- Storage TLS 1.2 enforced
- Storage containers private access enforced

### ❌ Gaps
- No VNet, NSG, or private endpoints
- Public network access not explicitly disabled on Search service
- Diagnostic settings conditional — monitoring may be absent in some deployments
- No Key Vault for any credential management

---

## Cost Optimization

### ✅ Compliant
- Semantic search tier dynamically set based on SKU (avoids over-provisioning)
- Standard SKU used for full semantic capabilities
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No query volume or replica scaling alerts

---

## Operational Excellence

### ✅ Compliant
- Semantic ranker enabled via dynamic SKU detection
- RBAC role assignment (no API key dependency)
- All 6 CAF tags present

### ❌ Gaps
- Diagnostic settings conditional on `var.enable_diagnostics` — should be unconditional
- No dedicated Log Analytics workspace created in this pattern (relies on externally supplied workspace ID)
- No monitor alert rules for search throttling or query latency

---

## Performance Efficiency

### ✅ Compliant
- Semantic ranking plan dynamically configured for the SKU tier
- Standard SKU enables partition and replica scaling
- Storage Blob Data Reader RBAC avoids unnecessary data plane overhead

### ❌ Gaps
- No replica count variable for HA/performance scaling
- No partition count variable for index capacity scaling
- No autoscale or performance threshold alerts

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Conditional diagnostics | Remove conditional; always create `azurerm_log_analytics_workspace` and `azurerm_monitor_diagnostic_setting` unconditionally |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network isolation | Add VNet, subnet, private endpoints for Search and Storage; disable public network access on Search |
| Medium | No HA configuration | Add `replica_count` and `partition_count` variables with defaults (2 replicas for HA) |
| Low | No alert rules | Add `azurerm_monitor_metric_alert` for search throttling and query latency |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% | Initial assessment. RBAC identity approach is correct; unconditional diagnostics and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Making diagnostic settings unconditional is a one-line fix — remove the `count` conditional and always deploy the workspace.
- Replica count = 2 is the minimum for an SLA-backed Search service; this should be a variable default.
