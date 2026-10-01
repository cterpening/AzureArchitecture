# CAF Assessment — Internal Load Balancer

**Last assessed:** 2026-10-02
**Pattern:** `networking/load-balancer-internal/`
**Source:** https://learn.microsoft.com/en-us/azure/load-balancer/load-balancer-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 2/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 14/29 checks passed (~48%)

---

## Reliability

### ✅ Compliant
- Standard SKU ILB (zone-redundant)
- Fully internal (no public IP)
- Health probe present (TCP port 80)

### ❌ Gaps
- Diagnostic settings reference `azurerm_lb.main` but resource is declared as `.this` — **deployment blocker**
- No backend VMs or NIC associations — ILB has no actual backends
- No HA Ports rule configured (needed for NVA transparent pass-through scenarios)

---

## Security

### ✅ Compliant
- Fully internal (no public IP — zero external attack surface)
- Standard SKU (zone-redundant, supports private traffic only)
- User-assigned managed identity created

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- No NSG on backend subnet — lateral movement risk
- UAI created but not attached to any resource (ILB doesn't support identity directly)
- No backend VMs — compute security posture unknown

---

## Cost Optimization

### ✅ Compliant
- Standard SKU ILB (no per-rule cost for Standard tier)
- Minimal resource footprint
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No backend VMs to assess total cost

---

## Operational Excellence

### ✅ Compliant
- Standard Static-equivalent internal IP (Dynamic private IP)
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch — highest-priority fix
- No backend VM or NIC associations — ILB is non-functional
- No monitor alert for health probe failures or backend pool availability

---

## Performance Efficiency

### ✅ Compliant
- Standard SKU ILB supports high throughput
- Zone-redundant for cross-AZ traffic distribution

### ❌ Gaps
- No backend VMs — load distribution cannot be tested
- Health probe on TCP 80 (HTTP health probe preferred for web workloads)
- No HA Ports rule for NVA scenarios

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_lb.main` → `azurerm_lb.this` in diagnostic settings; check all other `.main` refs in same file |
| High | No backend VMs | Add `azurerm_linux_virtual_machine` (or `azurerm_network_interface_backend_address_pool_association`) to wire compute to ILB |
| High | No NSG on subnet | Add `azurerm_network_security_group` + `azurerm_subnet_network_security_group_association` on backend subnet |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Low | HTTP probe | Change `protocol = "TCP"` → `"Http"` on health probe for web-facing backends |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~48% | Initial assessment. ILB resource correct but has no backends — pattern is functionally incomplete. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
