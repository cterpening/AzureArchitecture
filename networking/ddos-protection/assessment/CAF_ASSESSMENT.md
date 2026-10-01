# CAF Assessment — DDoS Protection

**Last assessed:** 2026-10-02
**Pattern:** `networking/ddos-protection/`
**Source:** https://learn.microsoft.com/en-us/azure/ddos-protection/ddos-protection-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 6/7 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 23/32 checks passed (~72%)

---

## Reliability

### ✅ Compliant
- DDoS Standard plan attached to VNet at deploy time
- Metric alert fires on `IfUnderDDoSAttack` with email action group
- DDoS-specific diagnostic categories (MitigationFlowLogs, MitigationReports, DDoSProtectionNotifications)
- Standard Static public IP (zone-redundant) with AllMetrics diagnostics
- Variable validation (env enum, name regex)
- `random_string` suffix for globally unique resource names

### ❌ Gaps
- No NSGs on web and app subnets — intra-subnet traffic unrestricted
- No Application Gateway or WAF in front of the protected public IP

---

## Security

### ✅ Compliant
- DDoS Standard plan provides adaptive tuning and attack mitigation
- Metric alert immediately notifies on active DDoS attack
- DDoS-specific diagnostic log categories explicitly named and retained
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- No NSGs on web/app subnets (only DDoS on the public IP layer)
- No Application Gateway or WAF for L7 attack mitigation
- UAI created but not attached to any resource
- No private endpoints for backend services

---

## Cost Optimization

### ✅ Compliant
- Standard tier DDoS with cost-appropriate subnet sizing
- Log Analytics on PerGB2018
- Alert-on-attack pattern avoids unnecessary monitoring overhead

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — DDoS Standard Plan is one of the highest-cost networking resources (~$2,944/month)
- No cost anomaly alert for DDoS Plan charges

---

## Operational Excellence

### ✅ Compliant
- DDoS metric alert with email action group configured
- Diagnostic categories explicitly named (not `allLogs`)
- Variable validation ensures correct deployment parameters
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for NSG flow logs or unusual traffic patterns

---

## Performance Efficiency

### ✅ Compliant
- Zone-redundant public IP prefix for high availability
- DDoS mitigation is automatic and adaptive — no performance overhead during normal operation

### ❌ Gaps
- No Application Gateway for L7 load balancing and caching
- No NSGs — traffic flows unrestricted to backend subnets during and after DDoS events

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No NSGs on subnets | Add `azurerm_network_security_group` + association for web and app subnets with appropriate inbound rules |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — DDoS Standard Plan costs ~$2,944/month |
| Medium | No WAF/App Gateway | Add `azurerm_application_gateway` (WAF_v2) for L7 protection complementing DDoS L3/L4 |
| Medium | UAI not wired | Attach UAI to a resource or remove if unused |
| Low | No NSG flow logs | Add `azurerm_network_watcher_flow_log` on NSG once NSGs are added |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~72% | Initial assessment. Strongest DDoS-focused pattern in repo; NSG gaps and budget alert are primary improvements. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is one of the more complete networking patterns — the DDoS alert + diagnostic categories + variable validation are all excellent practices.
- **DDoS Standard Plan is approximately $2,944/month** — the most expensive single resource in the networking group. Always document this cost in the README and add budget alerts.
- DDoS Standard + WAF_v2 Application Gateway is the recommended combination for comprehensive L3-L7 protection.
