# CAF Assessment — Application Gateway v2

**Last assessed:** 2026-10-02
**Pattern:** `networking/application-gateway-v2/`
**Source:** https://learn.microsoft.com/en-us/azure/application-gateway/overview-v2
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 16/31 checks passed (~52%)

---

## Reliability

### ✅ Compliant
- WAF_v2 SKU with Prevention mode and OWASP 3.2 ruleset
- Standard Static public IP (required for WAF_v2)
- User-assigned managed identity (for Key Vault cert integration)
- Log Analytics workspace deployed

### ❌ Gaps
- Diagnostic settings reference `azurerm_application_gateway.main` but resource is declared as `.this` — **deployment blocker**
- No HTTPS listener or TLS certificate — only HTTP (port 80) listener configured
- No autoscale configuration
- Backend uses HTTP — no end-to-end TLS

---

## Security

### ✅ Compliant
- WAF_v2 SKU in Prevention mode
- OWASP 3.2 ruleset enabled
- User-assigned managed identity (prepared for Key Vault cert integration)
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- No HTTPS listener — all traffic in cleartext (HTTP only)
- No end-to-end TLS to backend (backend on HTTP port 80)
- No custom WAF rules
- No Key Vault certificate integrated (UAI present but not wired to a cert)

---

## Cost Optimization

### ✅ Compliant
- WAF_v2 autoscaling capacity variable-driven
- Standard Static public IP (Standard SKU — appropriate for WAF_v2)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No autoscale policy — gateway runs at fixed capacity

---

## Operational Excellence

### ✅ Compliant
- WAF_v2 with OWASP 3.2 ruleset (industry standard)
- User-assigned identity for future cert management
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch — highest-priority fix
- No HTTPS listener — TLS termination not configured
- No monitor alert for WAF-blocked requests or backend health

---

## Performance Efficiency

### ✅ Compliant
- WAF_v2 supports autoscale (capacity units variable-driven)
- Standard Static public IP enables zone redundancy with WAF_v2

### ❌ Gaps
- No autoscale setting (`azurerm_monitor_autoscale_setting`) configured
- No connection draining configuration for zero-downtime deployments

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_application_gateway.main` → `azurerm_application_gateway.this` in diagnostic settings |
| High | No HTTPS | Add HTTPS listener with `azurerm_key_vault_certificate` reference; add HTTP→HTTPS redirect rule |
| High | No end-to-end TLS | Change backend HTTP settings from port 80 to HTTPS 443 with certificate verification |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No autoscale | Add `autoscale_configuration { min_capacity = 1; max_capacity = 10 }` block |
| Low | No custom WAF rules | Add custom WAF rules for rate limiting and geo-blocking as needed |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% | Initial assessment. WAF posture is strong; TLS configuration and diagnostic ref are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- HTTP-only listener is acceptable for sandbox but must never be deployed to production — HTTPS is non-negotiable for any public-facing gateway.
- The user-assigned identity is correctly provisioned for Key Vault cert integration — adding the certificate and HTTPS listener is the logical next step.
