# CAF Assessment — Azure Front Door CDN

**Last assessed:** 2026-10-02
**Pattern:** `web/azure-front-door-cdn/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 13/24 total checks passed (~54%)

---

## Reliability

### ✅ Compliant
- Globally distributed edge infrastructure with Front Door Standard profile (`Standard_AzureFrontDoor`).
- Origin load balancing settings configured with sample sizes and health probe thresholds (`load_balancing`).
- Dedicated origin group and route configurations separating routing rules from origins.

### ❌ Gaps
- Only a single origin (`origin-main`) configured; no secondary origin or active-active failover endpoints.
- Health probe settings block is missing from `azurerm_cdn_frontdoor_origin_group.this`.

---

## Security

### ✅ Compliant
- HTTPS enforced on routing rules (`supported_protocols = ["Https"]`, `forwarding_protocol = "HttpsOnly"`).
- Automatic HTTP to HTTPS redirection enabled (`https_redirect_enabled = true`).
- Origin certificate name check enabled (`certificate_name_check_enabled = true`).
- User-assigned managed identity created for management access (`azurerm_user_assigned_identity.main`).

### ❌ Gaps
- No Front Door Web Application Firewall (WAF) policy (`azurerm_cdn_frontdoor_security_policy` / `azurerm_cdn_frontdoor_firewall_policy`) configured.
- No private link connection configured to the backend origin; relies on public origin resolution.
- No customer-managed key (CMK) encryption enabled.

---

## Cost Optimization

### ✅ Compliant
- Standard Azure Front Door SKU used to balance enterprise routing capabilities with cost-efficiency.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- No caching rules or compression configuration defined in routes to offload backend bandwidth consumption.
- Origin egress traffic not optimized through caching policies.

---

## Operational Excellence

### ✅ Compliant
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Diagnostic settings capture all logs and metrics (`azurerm_monitor_diagnostic_setting.main`).
- Tagging applied across Front Door profile, endpoints, and resource groups.

### ❌ Gaps
- Custom domains and SSL certificate life-cycle automation not defined (using default Azure domain only).
- Diagnostic target resource references `azurerm_cdn_frontdoor_profile.main.id` while profile is named `this`.

---

## Performance Efficiency

### ✅ Compliant
- Anycast DNS and global POP network accelerate content delivery and dynamic site acceleration.
- Modern Azure Front Door Standard tier replaces legacy classic CDN architectures.
- Metric logging enabled to monitor edge latency and error rates (`AllMetrics`).

### ❌ Gaps
- Edge caching and response compression not enabled on the default route (`cdn_frontdoor_route`).
- No custom ruleset engine attached for URL rewrites or header manipulations.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Missing WAF Policy | Add `azurerm_cdn_frontdoor_firewall_policy` and attach via security policy | [ ] |
| High | Origin Health Probe missing | Add `health_probe` configuration block to `azurerm_cdn_frontdoor_origin_group` | [ ] |
| Medium | Missing Cache Configuration | Configure caching, compression, and query-string handling on route | [ ] |
| Low | Custom Domain & TLS | Add `azurerm_cdn_frontdoor_custom_domain` with managed TLS certificate | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~54% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Front Door configuration uses modern `azurerm_cdn_frontdoor_*` resources (AFD v2 Standard tier)._
