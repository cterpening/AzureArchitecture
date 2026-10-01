# CAF Assessment — Front Door Private Link

**Last assessed:** 2026-10-02
**Pattern:** `networking/front-door-private-link/`
**Source:** https://learn.microsoft.com/en-us/azure/frontdoor/private-link
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 21/32 checks passed (~66%)

---

## Reliability

### ✅ Compliant
- Premium SKU Front Door (required for Private Link)
- HTTPS-only forwarding + HTTP→HTTPS redirect enforced
- `certificate_name_check_enabled = true`
- Detailed per-category diagnostic retention (AccessLog, HealthProbeLog, WAFLog, AllMetrics)

### ❌ Gaps
- Private Link origin not wired despite being the pattern's purpose (no `private_link` block on origin)
- No WAF policy attached (no `azurerm_cdn_frontdoor_firewall_policy` or security policy)
- No backend service defined (origin_host_name is a variable placeholder)

---

## Security

### ✅ Compliant
- Premium SKU with Private Link capability
- HTTPS-only with certificate name check
- Comprehensive diagnostic coverage (AccessLog + WAFLog)
- User-assigned managed identity
- All 6 mandatory CAF tags present

### ❌ Gaps
- Private Link origin block not configured — pattern's purpose not implemented
- No WAF policy (`azurerm_cdn_frontdoor_firewall_policy`) attached — WAFLog diagnostic present but no WAF to generate logs
- No backend service — origin target is a placeholder variable

---

## Cost Optimization

### ✅ Compliant
- Premium SKU (required for Private Link and WAF)
- Per-category diagnostic retention reduces unnecessary log retention
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Premium SKU cost (~$330/month minimum) not budgeted

---

## Operational Excellence

### ✅ Compliant
- Detailed per-category diagnostic retention policies
- HTTPS enforced end-to-end in route configuration
- All 6 CAF tags present
- User-assigned identity for cert management readiness

### ❌ Gaps
- Private Link origin not configured — core pattern functionality missing

---

## Performance Efficiency

### ✅ Compliant
- Premium SKU enables Anycast routing to 200+ PoPs globally
- Health probe at 30-second interval
- HTTPS-only with certificate verification

### ❌ Gaps
- No caching rule configured for static assets
- No compression configuration for text assets

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Private Link not wired | Add `private_link { request_message = "Please approve"; location = ...; target_type = "sites"; target_resource_id = ... }` block to `azurerm_cdn_frontdoor_origin` resource |
| High | No WAF policy | Add `azurerm_cdn_frontdoor_firewall_policy` (Prevention mode, DRS 1.0) + `azurerm_cdn_frontdoor_security_policy` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No backend defined | Replace `origin_host_name` placeholder variable with a concrete backend (App Service or Load Balancer) |
| Low | No caching | Add `azurerm_cdn_frontdoor_rule_set` with caching rules for static assets |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~66% | Initial assessment. Front Door Premium correctly configured; Private Link origin and WAF policy are critical missing pieces. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern is specifically about Private Link origins — not implementing the `private_link` block on the origin resource defeats the pattern's purpose.
- WAF policy is strongly recommended for any Premium Front Door — without it, the WAFLog diagnostic category produces no logs.
- Private Link origin approval may require manual approval in the Azure portal for the first connection.
