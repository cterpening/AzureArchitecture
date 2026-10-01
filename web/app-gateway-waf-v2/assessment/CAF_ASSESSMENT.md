# CAF Assessment — Application Gateway WAF v2

**Last assessed:** 2026-10-02
**Pattern:** `web/app-gateway-waf-v2/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 4/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 15/24 total checks passed (~63%)

---

## Reliability

### ✅ Compliant
- Application Gateway deployed with multi-instance capacity (`var.capacity = 2`) for high availability.
- Standard Static Public IP allocated for gateway endpoints (`azurerm_public_ip.agw`).
- Dedicated subnet created and isolated for Application Gateway workloads (`azurerm_subnet.agw`).

### ❌ Gaps
- Availability zones are not explicitly specified in the `azurerm_application_gateway` resource (`zones = ["1", "2", "3"]`).
- No secondary regional gateway or global failover routing (e.g., Azure Front Door or Traffic Manager) configured.

---

## Security

### ✅ Compliant
- Web Application Firewall enabled in `Prevention` mode using OWASP 3.2 rule set (`waf_configuration`).
- User-assigned managed identity attached to Application Gateway (`azurerm_user_assigned_identity.main`).
- Backend HTTP settings enforce HTTPS protocol (`protocol = "Https"`).
- Comprehensive diagnostic logging captures access, firewall, and performance logs (`ApplicationGatewayFirewallLog`).

### ❌ Gaps
- Frontend HTTP listener accepts unencrypted port 80 traffic without an automated HTTPS redirect rule.
- No customer-managed key (CMK) encryption configured for gateway configurations or associated storage.
- No private frontend IP configuration or private endpoint defined.

---

## Cost Optimization

### ✅ Compliant
- Sizable capacity parameter allows right-sizing based on workload demand (`var.capacity`).

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- Fixed capacity configuration instead of autoscaling configuration (`autoscale_configuration { min_capacity, max_capacity }`).
- Gateway capacity remains active and billable during low-traffic periods.

---

## Operational Excellence

### ✅ Compliant
- Detailed Log Analytics diagnostic settings capturing all gateway logging categories (`azurerm_monitor_diagnostic_setting.agw`).
- Consistent tagging applied across all network, compute, and identity resources (`local.common_tags`).
- Parametric resource naming with random suffix collision prevention.
- Clean separation of networking subnets and security configurations.

### ❌ Gaps
- No custom WAF policy (`azurerm_web_application_firewall_policy`) resource utilized; uses deprecated inline `waf_configuration`.

---

## Performance Efficiency

### ✅ Compliant
- Standard WAF_v2 tier provides enhanced performance and faster provisioning times.
- Gateway metrics routed to Log Analytics for load and latency monitoring (`AllMetrics`).
- Configurable capacity up to 125 instances for elastic workloads.

### ❌ Gaps
- No dynamic autoscale configuration configured to scale automatically between minimum and maximum instances.
- Cookie-based affinity is disabled, which is good for stateless backends, but no custom health probes are defined.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Deprecated inline WAF config | Migrate `waf_configuration` to `azurerm_web_application_firewall_policy` | [ ] |
| High | Unencrypted port 80 listener | Add HTTP to HTTPS redirect rule and listener | [ ] |
| Medium | Missing Availability Zones | Add `zones = ["1", "2", "3"]` to Application Gateway and Public IP | [ ] |
| Medium | Fixed capacity pricing | Replace `capacity` with `autoscale_configuration` block | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Application Gateway WAF v2 configuration uses inline WAF settings; best practice for AzureRM 3.x+ is an external `azurerm_web_application_firewall_policy`._
