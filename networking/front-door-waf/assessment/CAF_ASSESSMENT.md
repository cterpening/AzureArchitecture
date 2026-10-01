# CAF Assessment — Front Door WAF

**Last assessed:** 2026-10-02
**Pattern:** `networking/front-door-waf/`
**Source:** https://learn.microsoft.com/en-us/azure/web-application-firewall/afds/afds-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/7 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 24/33 checks passed (~73%)

---

## Reliability

### ✅ Compliant
- WAF in Prevention mode with DRS 1.0 + BotManager 1.0
- Dual diagnostic settings (Front Door + App Service)
- Application Insights wired to Web App
- HTTPS-only enforced end-to-end
- System-assigned identity on Web App

### ❌ Gaps
- App Service origin has no private endpoint (publicly accessible origin)
- No Key Vault for managed TLS certificate

---

## Security

### ✅ Compliant
- WAF Prevention mode with DRS 1.0 + BotManager 1.0 ruleset
- Custom rate-limit rule for API paths
- System-assigned managed identity on Web App
- Dual diagnostics (FD AccessLog + WAFLog; App HTTPLogs + AllMetrics)
- HTTPS-only enforced
- All 6 mandatory CAF tags present

### ❌ Gaps
- App Service origin has no private endpoint — WAF can be bypassed by direct access to App Service
- WAF custom rule label mismatch: rule name is "BlockSuspiciousUserAgent" but action matches on URI path (`/api/`) — should be corrected for clarity
- No Key Vault or managed TLS certificate for custom domain

---

## Cost Optimization

### ✅ Compliant
- Premium SKU Front Door (required for WAF rules + Bot Manager)
- App Service on Standard S1 (right-sized for sandbox)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Combined Front Door Premium + App Service Standard has material monthly cost

---

## Operational Excellence

### ✅ Compliant
- Dual diagnostic settings correctly configured (Front Door + App Service separately)
- WAF custom rule as code (reproducible)
- Application Insights for runtime telemetry
- HTTPS redirect route configured
- All 6 CAF tags present

### ❌ Gaps
- WAF rule name/label mismatch reduces clarity for incident response

---

## Performance Efficiency

### ✅ Compliant
- Premium Front Door with global Anycast routing
- Custom rate-limit rule prevents API abuse
- App Insights for performance monitoring
- HTTPS with certificate verification end-to-end

### ❌ Gaps
- No caching rule configured for static assets
- No App Service autoscale (`azurerm_monitor_autoscale_setting`)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No App Service PE | Add `azurerm_private_endpoint` for App Service; add `azurerm_cdn_frontdoor_origin` `private_link` block; restrict App Service to Front Door service tag only via access restriction |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | Rule label mismatch | Rename custom WAF rule from "BlockSuspiciousUserAgent" to "RateLimitApiPaths" to match the actual condition |
| Medium | No App Service autoscale | Add `azurerm_monitor_autoscale_setting` for App Service Plan |
| Low | No caching | Add Front Door rule set with cache duration for static assets |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~73% | Initial assessment. One of the strongest networking patterns; App Service PE and budget alert are primary improvements. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Without a private endpoint on App Service, an attacker who discovers the origin hostname can bypass the WAF entirely. The access restriction (restrict to Front Door service tag) + private endpoint combination is the recommended mitigation.
- This pattern is one of the most complete in the networking group — WAF, BotManager, dual diagnostics, and HTTPS enforcement are all correctly implemented.
