# CAF Assessment — CDN Blob Static Site

**Last assessed:** 2026-10-02
**Pattern:** `web/cdn-blob-static-site/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 14/24 total checks passed (~58%)

---

## Reliability

### ✅ Compliant
- Storage Account static website hosting enabled with index and custom 404 error documents (`static_website`).
- Globally distributed Azure CDN Profile (`Standard_Microsoft`) fronting Blob storage.
- Standard storage account configured with StorageV2 architecture (`account_kind = "StorageV2"`).

### ❌ Gaps
- Locally Redundant Storage (`LRS`) used; production requires `ZRS` or `GRS` for regional resiliency.
- No secondary regional storage account or CDN multi-origin failover configuration.

---

## Security

### ✅ Compliant
- CDN endpoint explicitly disables plain HTTP (`is_http_allowed = false`) and enables HTTPS (`is_https_allowed = true`).
- CDN delivery rule enforces HTTPS redirect (`delivery_rule { name = "EnforceHTTPS" }`).
- User-assigned managed identity created (`azurerm_user_assigned_identity.main`).
- Diagnostic setting configured to monitor storage account telemetry (`azurerm_monitor_diagnostic_setting.main`).

### ❌ Gaps
- Storage account allows public anonymous blob/web endpoint access without private endpoints or storage firewall rules.
- Storage account missing explicit `min_tls_version = "TLS1_2"` attribute.
- No customer-managed key (CMK) encryption enabled.
- CDN profile lacks a Web Application Firewall (WAF) policy.

---

## Cost Optimization

### ✅ Compliant
- Standard storage tier and pay-as-you-go Azure CDN Standard SKU minimize fixed infrastructure costs.
- CDN edge caching drastically reduces storage egress and transaction costs.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- Storage account lacks blob lifecycle management rules for old assets or access logs.

---

## Operational Excellence

### ✅ Compliant
- Dedicated Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.law`).
- Diagnostic settings attached for storage account monitoring.
- Standard tagging scheme applied across all resources (`local.tags`).

### ❌ Gaps
- CDN endpoint diagnostics are missing; only storage account diagnostics are configured.
- Static content deployment pipeline (e.g. `az storage blob sync`) is not defined.
- Diagnostic target references `azurerm_storage_account.main.id` while storage resource is named `static`.

---

## Performance Efficiency

### ✅ Compliant
- Global CDN edge caching accelerates static asset delivery to worldwide end users.
- Static website feature natively offloads web server compute overhead to Azure Storage.
- Query string caching behavior and delivery rules supported.

### ❌ Gaps
- No custom caching rules or HTTP compression (e.g., Gzip/Brotli) enabled on the CDN endpoint.
- Custom domain with edge SSL certificate not configured.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Storage diagnostic ID mismatch | Correct target ID in diagnostic setting to `azurerm_storage_account.static.id` | [ ] |
| High | Enforce minimum TLS version | Set `min_tls_version = "TLS1_2"` on `azurerm_storage_account.static` | [ ] |
| Medium | Storage resiliency | Upgrade `account_replication_type` from `LRS` to `ZRS` or `GRS` | [ ] |
| Medium | CDN diagnostics & compression | Enable CDN endpoint diagnostics and content compression | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Static website configuration uses native `azurerm_storage_account.static_website` with `azurerm_cdn_profile`._
