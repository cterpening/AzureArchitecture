# CAF Assessment — Virtual WAN Hub-Spoke

**Last assessed:** 2026-10-02
**Pattern:** `networking/virtual-wan-hub-spoke/`
**Source:** https://learn.microsoft.com/en-us/azure/virtual-wan/virtual-wan-about
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 20/32 checks passed (~63%)

---

## Reliability

### ✅ Compliant
- Standard vWAN (supports Firewall, site/user VPN, ER)
- `branch_to_branch_traffic_enabled = true`
- Spoke VNet routing configured on hub connections
- Conditional firewall deployment pattern

### ❌ Gaps
- Firewall is optional and defaults to `false` — no forced traffic inspection
- No VPN or ExpressRoute gateway in hub (on-premises connectivity absent)
- User-assigned identity tag inconsistency (`local.tags` vs `var.tags`)

---

## Security

### ✅ Compliant
- Standard vWAN with SecurityAdmin scope capability
- Firewall deployment option (conditional)
- Routing tables on spoke connections properly configured
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Firewall defaults to `false` — traffic inspection not enforced
- Firewall is Standard SKU — no IDPS or TLS inspection (Premium required)
- No firewall policy resource defined
- No VPN/ER gateway — no on-premises security boundary

---

## Cost Optimization

### ✅ Compliant
- Conditional firewall avoids cost in sandbox mode
- Standard vWAN SKU
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — vWAN + Firewall is expensive
- No VPN/ER gateways defined — actual connectivity costs not accounted for

---

## Operational Excellence

### ✅ Compliant
- Routing tables on spoke connections configured
- Conditional firewall deployment pattern
- Diagnostic settings on Virtual WAN
- All 6 CAF tags present

### ❌ Gaps
- Tag inconsistency (UAI uses `local.tags` vs `var.tags` elsewhere)

---

## Performance Efficiency

### ✅ Compliant
- Standard vWAN supports high-bandwidth hub-to-spoke routing
- `branch_to_branch_traffic_enabled` reduces hairpin latency
- Spoke routing tables configured for optimal path selection

### ❌ Gaps
- No VPN/ER gateway — on-premises performance not addressed
- Firewall Standard SKU limits throughput compared to Premium

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Firewall disabled by default | Change `var.deploy_firewall` default to `true` for production deployments; add `azurerm_firewall_policy` resource |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — vWAN + Firewall = significant monthly cost |
| Medium | Firewall Standard SKU | Upgrade to Premium SKU for IDPS and TLS inspection |
| Medium | No firewall policy | Add `azurerm_firewall_policy` with ThreatIntel Deny and rule collections |
| Low | Tag inconsistency | Standardize on `var.tags` or `local.common_tags` across all resources |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% | Initial assessment. vWAN topology correctly deployed; firewall enablement and policy are primary security gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
