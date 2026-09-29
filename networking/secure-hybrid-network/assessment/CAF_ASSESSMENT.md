# CAF Assessment — Secure Hybrid Network (DMZ)

**Last assessed:** 2026-09-29
**Pattern:** `networking/secure-hybrid-network/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/8 |
| Security | ✅ Compliant | 7/8 |
| Cost Optimization | ⚠️ Partial | 3/7 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ⚠️ Partial | 3/6 |

**Overall:** ⚠️ Partial — 23/36 checks passed (~64%)

---

## Reliability

### ✅ Compliant
- Azure Firewall deployed (stateful, zone-aware by SKU)
- NSGs on all subnets
- Diagnostic settings on network resources
- VPN Gateway present for on-premises connectivity

### ❌ Gaps
- No availability zone configuration on VPN Gateway or Azure Firewall (AZ SKU required)
- Single VPN Gateway — no active-active configuration
- No ExpressRoute fallback path documented
- No Azure Firewall Policy with threat intelligence configured

---

## Security

### ✅ Compliant
- Azure Firewall as central egress control
- NSGs on all subnets with deny-by-default posture
- Diagnostic settings on Firewall, NSG flow logs, VPN Gateway
- All 6 mandatory CAF tags present with defaults
- DMZ subnet isolated from internal subnets
- Route tables forcing traffic through firewall

### ❌ Gaps
- No managed identity (N/A for pure networking — acceptable)
- No Key Vault (N/A for this pattern)
- No RBAC role assignments on network resources (document least-privilege access)

---

## Cost Optimization

### ✅ Compliant
- Azure Firewall SKU variable-driven
- VPN Gateway SKU configurable
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert
- Azure Firewall Standard is significantly more expensive than Basic — no guidance on when to use each
- VPN Gateway active-standby by default — document cost vs active-active

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Firewall (all categories), NSG flow logs, VPN diagnostics
- Log Analytics workspace
- All 6 CAF tags present
- README and ARCHITECTURE.md present

### ❌ Gaps
- No Azure Monitor alert for Firewall health or VPN tunnel drops

---

## Performance Efficiency

### ✅ Compliant
- Azure Firewall scales automatically
- VPN Gateway SKU configurable for throughput requirements

### ❌ Gaps
- No Firewall Policy rule collection optimization guidance
- No BGP configuration for dynamic routing (static routes only)
- No bandwidth monitoring alert

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No VPN tunnel health alert | Add `azurerm_monitor_metric_alert` for VPN tunnel drop |
| Medium | No AZ on Firewall/VPN | Add `zones = ["1","2","3"]` on Firewall; use `VpnGw1AZ` SKU |
| Medium | No active-active VPN | Add `active_active = true` variable with documentation |
| Low | No RBAC docs | Add least-privilege RBAC guidance in README |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~64% | Initial assessment. No IaC changes — gaps documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
