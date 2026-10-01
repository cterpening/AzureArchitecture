# CAF Assessment — NAT Gateway Secure Egress

**Last assessed:** 2026-10-02
**Pattern:** `networking/nat-gateway-secure-egress/`
**Source:** https://learn.microsoft.com/en-us/azure/nat-gateway/nat-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 6/7 |
| Security | ✅ Compliant | 6/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 26/32 checks passed (~81%)

---

## Reliability

### ✅ Compliant
- NAT Gateway + IP prefix for predictable SNAT (eliminates SNAT port exhaustion)
- NSG with explicit `DenyInternetInbound` + `AllowVnetInbound` rules
- Bastion host for secure management access (no direct RDP/SSH exposure)
- Network Watcher + flow logs (v2) with traffic analytics
- Zone-redundant public IP for Bastion
- Variable validation (env enum, name regex)

### ❌ Gaps
- NAT Gateway pinned to zone 1 but IP prefix is zone-redundant — zone alignment inconsistency

---

## Security

### ✅ Compliant
- `DenyInternetInbound` NSG rule explicitly blocks all inbound internet traffic
- Bastion host for zero-exposure RDP/SSH access
- Network Watcher flow logs v2 with traffic analytics
- TLS 1.2 on flow log storage account
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- UAI created but not attached to any resource
- No Bastion diagnostic setting (session activity not logged)

---

## Cost Optimization

### ✅ Compliant
- IP prefix (public IP prefix) avoids per-IP cost for SNAT pool
- Flow logs v2 with traffic analytics (10-minute aggregation reduces data volume)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No budget alert for NAT Gateway data processing charges (charged per GB)

---

## Operational Excellence

### ✅ Compliant
- Flow logs + traffic analytics provide complete egress visibility
- Diagnostic settings on NAT Gateway
- Variable validation prevents misconfiguration
- All 6 CAF tags present

### ❌ Gaps
- No Bastion diagnostic setting — privileged access sessions not logged

---

## Performance Efficiency

### ✅ Compliant
- IP prefix eliminates SNAT exhaustion for high-connection workloads
- Zone-redundant public IPs for high availability
- Traffic analytics for capacity planning

### ❌ Gaps
- NAT Gateway in zone 1 only — `zone = ["1"]` should match IP prefix zone-redundancy or be set to null for zone-redundant NAT GW

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — NAT GW charges per processed GB |
| Medium | Bastion missing diagnostics | Add `azurerm_monitor_diagnostic_setting` for Bastion host (BastionAuditLogs) |
| Medium | Zone alignment | Change NAT GW `zones = ["1"]` to `zones = null` (zone-redundant) to match IP prefix redundancy |
| Low | UAI not wired | Remove UAI if unused, or attach to a specific resource (e.g. flow log storage account) |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~81% | Initial assessment. One of the strongest networking patterns — comprehensive egress control with NSG, Bastion, and flow logs. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the highest-scoring networking pattern in this assessment batch (~81%). The combination of NAT Gateway + IP prefix + NSG + Bastion + Network Watcher + flow logs is a production-ready egress security foundation.
- The only substantive gaps are the Bastion diagnostic setting and the budget alert.
