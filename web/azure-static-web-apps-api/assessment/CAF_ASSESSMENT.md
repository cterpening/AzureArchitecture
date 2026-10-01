# CAF Assessment — Azure Static Web Apps with API

**Last assessed:** 2026-10-02
**Pattern:** `web/azure-static-web-apps-api/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 12/24 total checks passed (~50%)

---

## Reliability

### ✅ Compliant
- Globally distributed hosting powered by Azure Static Web Apps edge network.
- Standard SKU (`sku_tier = "Standard"`) provides enterprise SLA and dedicated custom domain support.
- Application Insights provisioned for telemetry and failure detection (`azurerm_application_insights.this`).

### ❌ Gaps
- No multi-region backend API failover or linked backend redundancy configured.
- No automated backup/restore strategy defined for static content.

---

## Security

### ✅ Compliant
- Static Web Apps automatically enforce TLS 1.2+ and issue free SSL certificates on all endpoints.
- User-assigned managed identity created for identity-based operations (`azurerm_user_assigned_identity.main`).

### ❌ Gaps
- No private endpoints configured; custom backends and static assets are publicly accessible.
- No customer-managed key (CMK) encryption enabled.
- No integrated Azure API Management or Front Door WAF policy fronting the API.
- Enterprise authentication providers (Azure AD, GitHub, custom OpenID) are not configured.

---

## Cost Optimization

### ✅ Compliant
- Static Web Apps Standard tier provides cost-effective hosting with inclusive bandwidth and API executions.
- Serverless API integration minimizes compute spend when idle.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- Log Analytics workspace and Application Insights lack explicit data retention and daily ingestion caps.

---

## Operational Excellence

### ✅ Compliant
- Application Insights integrated for frontend and API diagnostics (`azurerm_application_insights.this`).
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Tagging applied across resource group and SWA resources.

### ❌ Gaps
- CI/CD build configuration and repository linking (e.g. GitHub Actions / Azure DevOps token) not configured.
- Diagnostic settings target references non-existent `azurerm_static_site.main.id`.

---

## Performance Efficiency

### ✅ Compliant
- Globally distributed content distribution via Azure SWA edge points of presence.
- Application Insights captures end-user page load times and backend API latencies.

### ❌ Gaps
- Backend API linking (e.g. Bring Your Own Azure Functions, Container Apps, or API Management) is not explicitly configured.
- No custom caching headers or route-level compression configuration defined.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | SWA diagnostic mismatch | Correct diagnostic setting target to `azurerm_static_web_app.this.id` | [ ] |
| High | Linked backend API missing | Configure `azurerm_static_web_app_function_app_registration` or linked backend | [ ] |
| Medium | Custom Domain & Auth | Add custom domain and configure authentication provider | [ ] |
| Low | Ingestion capping | Set `daily_quota_gb` on Log Analytics workspace | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Static Web App uses `azurerm_static_web_app` resource; diagnostic settings currently reference legacy `azurerm_static_site.main.id`._
