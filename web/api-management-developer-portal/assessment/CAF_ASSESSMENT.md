# CAF Assessment — API Management Developer Portal

**Last assessed:** 2026-10-02
**Pattern:** `web/api-management-developer-portal/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 11/24 total checks passed (~46%)

---

## Reliability

### ✅ Compliant
- Resource group isolation with tagging applied (`azurerm_resource_group.this`).
- Dedicated API Management instance provisioned for portal hosting (`azurerm_api_management.this`).

### ❌ Gaps
- Single-region deployment without secondary gateway or zone redundancy.
- `Developer_1` SKU used without SLA; unsuited for high-availability production workloads.
- No automated backup or configuration restore mechanism for portal content.

---

## Security

### ✅ Compliant
- System-assigned managed identity enabled on API Management (`identity { type = "SystemAssigned" }`).
- Diagnostic setting configured to capture all log categories (`category_group = "allLogs"`).
- Standard classification tagging applied across resources (`DataClassification = "internal"`).

### ❌ Gaps
- No private endpoints or Virtual Network injection; developer portal and gateway endpoints are publicly accessible.
- No customer-managed key (CMK) encryption configured for developer portal data and APIM storage.
- No custom domain with custom TLS certificate or minimum TLS 1.2+ cipher policy explicitly declared.

---

## Cost Optimization

### ✅ Compliant
- Low-cost `Developer_1` SKU utilized for development portal validation.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- No auto-scaling rules or capacity management defined.
- Log retention fixed at 30 days without archival tiering.

---

## Operational Excellence

### ✅ Compliant
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Diagnostic setting covers all logs and all metrics (`azurerm_monitor_diagnostic_setting.main`).
- Consistent tagging structure applied across all resources.

### ❌ Gaps
- Developer portal content publication is manual; no Git integration or automated release pipeline defined.
- Hardcoded resource group and workspace naming lacks random suffix to avoid deployment naming collisions.

---

## Performance Efficiency

### ✅ Compliant
- Diagnostic metrics enabled for traffic and latency monitoring (`AllMetrics`).
- Standard API gateway endpoints exposed for portal and consumer interactions.

### ❌ Gaps
- Developer tier lacks dedicated compute units and caching scale-out capabilities.
- No external Redis cache configured for response acceleration or session state.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Public endpoint exposure | Configure APIM virtual network integration (Internal mode) and private endpoints | [ ] |
| High | Developer tier in production | Parameterize SKU to allow `StandardV2` or `Premium` tiers | [ ] |
| Medium | Customer-managed key encryption | Add Key Vault integration with customer-managed key support | [ ] |
| Low | Custom domain & TLS hardening | Configure custom domain with managed or Key Vault TLS certificate | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Note: Resource names in diagnostic settings reference `azurerm_api_management.main.id` while the APIM resource is defined as `azurerm_api_management.this`._
