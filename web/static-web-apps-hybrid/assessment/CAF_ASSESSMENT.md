# CAF Assessment — Static Web Apps Hybrid

**Last assessed:** 2026-10-02
**Pattern:** `web/static-web-apps-hybrid/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 11/24 total checks passed (~46%)

---

## Reliability

### ✅ Compliant
- Globally distributed edge hosting via Azure Static Web Apps.
- Configurable SKU tier supporting Standard production workloads.

### ❌ Gaps
- Single-region resource metadata deployment without hybrid backend failover configured.
- No automated backup or static artifact sync pipeline defined.

---

## Security

### ✅ Compliant
- User-assigned managed identity created (`azurerm_user_assigned_identity.main`).
- Automatic TLS certificate management and TLS 1.2+ enforced natively by Azure Static Web Apps.

### ❌ Gaps
- No private endpoints or backend network isolation configured.
- No customer-managed key (CMK) encryption enabled.
- No authentication/authorization providers (e.g. Entra ID, GitHub) configured on SWA routes.
- No Web Application Firewall (WAF) or Front Door fronting the hybrid endpoints.

---

## Cost Optimization

### ✅ Compliant
- SWA serverless pricing model minimizes cost overhead for static content and serverless routing.
- Parameterized SKU tier enables cost controls across development and staging environments.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- Log Analytics retention fixed at 30 days without ingestion volume limits.

---

## Operational Excellence

### ✅ Compliant
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Modular structure separating `main.tf`, `swa.tf`, `locals.tf`, `variables.tf`, and `outputs.tf`.
- Standard tagging scheme applied across all resources (`local.tags`).

### ❌ Gaps
- Diagnostic setting target references invalid resource `azurerm_static_site.main.id` instead of `azurerm_static_web_app.main.id`.
- Hybrid backend compute linkage (e.g., Azure Functions, App Service, or Container Apps) is not defined.

---

## Performance Efficiency

### ✅ Compliant
- Global anycast edge points of presence deliver low latency for static assets worldwide.
- Metric telemetry streaming enabled in diagnostic settings (`AllMetrics`).

### ❌ Gaps
- Hybrid backend API integration is not provisioned; relies purely on client-side routing.
- Custom domain and CDN routing acceleration rules not configured.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | SWA diagnostic mismatch | Correct diagnostic setting target to `azurerm_static_web_app.main.id` | [ ] |
| High | Hybrid backend linkage | Configure linked backend using Azure Container Apps or App Service | [ ] |
| Medium | Customer-managed key encryption | Add Key Vault integration with customer-managed keys | [ ] |
| Low | Custom domain & SSL | Add `azurerm_static_web_app_custom_domain` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Hybrid Static Web App pattern configuration is split between `main.tf` and `swa.tf`._
