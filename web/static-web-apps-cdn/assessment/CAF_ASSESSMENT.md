# CAF Assessment — Static Web Apps with CDN

**Last assessed:** 2026-10-02
**Pattern:** `web/static-web-apps-cdn/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 4/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ⚠️ Partial | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 16/24 total checks passed (~67%)

---

## Reliability

### ✅ Compliant
- Geo-Redundant Storage (`GRS`) replication enabled for asset storage resilience (`account_replication_type = "GRS"`).
- Soft delete retention policy (7 days) enabled on blob storage to prevent accidental data loss.
- Static Web Apps Standard tier provides multi-region global distribution.

### ❌ Gaps
- Azure CDN endpoint points only to a single primary blob origin without backup origin failover.
- No automated backup/sync mechanism defined for blob static assets.

---

## Security

### ✅ Compliant
- Minimum TLS version enforced on Storage Account (`min_tls_version = "TLS1_2"`).
- Plain HTTP traffic blocked on CDN endpoint (`is_http_allowed = false`) and HTTPS redirection enforced (`delivery_rule { name = "EnforceHTTPS" }`).
- User-assigned managed identity created (`azurerm_user_assigned_identity.main`).
- CORS rules explicitly defined for blob storage operations.

### ❌ Gaps
- Media storage container allows public anonymous blob access (`container_access_type = "blob"`).
- No private endpoints configured between CDN and Storage Account.
- No customer-managed key (CMK) encryption enabled.
- CDN profile lacks a Web Application Firewall (WAF) policy.

---

## Cost Optimization

### ✅ Compliant
- Static Web App Standard SKU coupled with pay-per-use Azure CDN Standard provides optimal price-to-performance.
- Query string caching set to `IgnoreQueryString` to maximize CDN edge cache hits and minimize origin bandwidth costs.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- Storage account lacks automated blob tiering (Cool/Archive) or lifecycle management policies.

---

## Operational Excellence

### ✅ Compliant
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Diagnostic settings attached for both CDN endpoint (`AzureCdnAccessLog`) and Storage Blob services (`StorageRead`, `StorageWrite`).
- Standardized tagging applied consistently across all resources (`local.common_tags`).

### ❌ Gaps
- Static Web App deployment token (`static_web_app_api_key`) is output in Terraform without direct automated CI/CD pipeline integration.

---

## Performance Efficiency

### ✅ Compliant
- Azure CDN edge caching accelerates high-bandwidth media and static asset distribution.
- Static Web App provides global anycast edge termination for web frontend assets.
- Metric telemetry streaming enabled on CDN and Storage diagnostic settings (`AllMetrics`).

### ❌ Gaps
- Content compression (Gzip/Brotli) is not explicitly enabled on the CDN endpoint.
- Custom domain with dedicated edge SSL certificate not configured.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Anonymous blob container access | Restrict `container_access_type` to `private` and use CDN SAS or origin auth | [ ] |
| Medium | Customer-managed key encryption | Add Key Vault integration with customer-managed keys for Storage Account | [ ] |
| Medium | Content compression | Enable content compression on `azurerm_cdn_endpoint.assets` | [ ] |
| Low | Custom domain & WAF | Attach custom domain and Azure Front Door / CDN WAF policy | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~67% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Hybrid static architecture combining Azure Static Web Apps (for SPA app hosting) and Azure CDN + Blob Storage (for large static/media assets)._
