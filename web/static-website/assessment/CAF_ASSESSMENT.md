# CAF Assessment — Static Website

**Last assessed:** 2026-10-02
**Pattern:** `web/static-website/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ⚠️ Partial | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 15/24 total checks passed (~63%)

---

## Reliability

### ✅ Compliant
- Globally distributed edge hosting via Azure Static Web Apps (`azurerm_static_web_app.main`).
- Application Insights integration for proactive error detection and service health monitoring (`azurerm_application_insights.main`).
- Configurable SKU size and tier for enterprise production support.

### ❌ Gaps
- Single static deployment without secondary regional disaster recovery strategy.
- No automated backup/versioning for deployed static assets.

---

## Security

### ✅ Compliant
- Automatic TLS certificate management and TLS 1.2+ enforced by Azure Static Web Apps.
- User-assigned managed identity created (`azurerm_user_assigned_identity.main`).
- Custom domain configuration supports CNAME delegation with managed SSL certificates (`azurerm_static_web_app_custom_domain.main`).

### ❌ Gaps
- No private endpoints configured; public web exposure cannot be restricted without Enterprise tier configuration.
- No customer-managed key (CMK) encryption enabled.
- Diagnostic target incorrectly references `azurerm_storage_account.main.id` in `monitoring.tf`.
- No Web Application Firewall (WAF) or Front Door fronting the site.

---

## Cost Optimization

### ✅ Compliant
- Static Web Apps Free and Standard tiers provide cost-effective static site hosting.
- Application Insights deployment is conditional via feature flag (`var.enable_application_insights`).

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- Log Analytics retention default lacks lifecycle optimization for sandbox deployments.

---

## Operational Excellence

### ✅ Compliant
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Application Insights integration captures application performance telemetry.
- Clean modular Terraform file organization (`main.tf`, `resource-group.tf`, `static-web-app.tf`, `monitoring.tf`, `locals.tf`, `variables.tf`, `outputs.tf`).
- Standardized tagging schema applied across all modules.

### ❌ Gaps
- Mismatched target resource ID in `monitoring.tf` diagnostic settings (`azurerm_storage_account.main.id`).

---

## Performance Efficiency

### ✅ Compliant
- Global anycast edge points of presence provide low-latency asset delivery.
- Application Insights telemetry provides end-user page performance and render times.
- Optional custom domain with automated SSL offloading.

### ❌ Gaps
- No custom caching headers or route-level compression configured.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Diagnostic setting target mismatch | Correct target ID in `monitoring.tf` to `azurerm_static_web_app.main.id` | [ ] |
| Medium | Customer-managed key encryption | Add Key Vault integration with customer-managed keys | [ ] |
| Medium | Custom route caching | Configure `staticwebapp.config.json` navigation and caching rules | [ ] |
| Low | Ingestion capping | Configure daily ingestion cap on Log Analytics workspace | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Configuration is partitioned across `static-web-app.tf`, `monitoring.tf`, `resource-group.tf`, and `locals.tf`._
