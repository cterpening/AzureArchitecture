# CAF Assessment — Azure Firewall Manager

**Last assessed:** 2026-10-02
**Pattern:** `networking/azure-firewall-manager/`
**Source:** https://learn.microsoft.com/en-us/azure/firewall-manager/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 3/8 |
| Cost Optimization | ⚠️ Partial | 2/5 |
| Operational Excellence | ⚠️ Partial | 2/6 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 11/30 checks passed (~37%)

---

## Reliability

### ✅ Compliant
- Premium SKU firewall policy (supports IDPS, TLS inspection)
- Threat Intelligence integration enabled
- User-assigned managed identity created

### ❌ Gaps
- Diagnostic settings target `azurerm_firewall.main` which does not exist in the file — **dangling reference**
- No `azurerm_firewall` or `azurerm_virtual_hub` resource defined
- No Virtual WAN hub or VNet attachment

---

## Security

### ✅ Compliant
- Premium SKU firewall policy
- Threat Intelligence integration enabled (Alert mode)
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Diagnostic settings reference non-existent `azurerm_firewall.main` — dangling ref
- No `azurerm_firewall` resource — actual firewall not deployed
- Threat Intelligence set to Alert (not Deny) — weaker posture than recommended
- No firewall rule collections (application, network, DNAT) defined
- No IDPS or TLS inspection configuration (policy supports it but not configured)

---

## Cost Optimization

### ✅ Compliant
- Premium policy is defined without a firewall instance (policy alone is free)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — Azure Firewall Premium is one of the highest-cost resources in Azure
- No firewall deployed — cost cannot be assessed

---

## Operational Excellence

### ✅ Compliant
- Premium policy with Log Analytics Insights integration on policy itself
- All 6 CAF tags present

### ❌ Gaps
- Dangling diagnostic reference to `azurerm_firewall.main`
- No firewall deployed — operational posture cannot be assessed
- No rule collections — policy is empty

---

## Performance Efficiency

### ✅ Compliant
- Premium policy supports IDPS for performance-aware threat detection

### ❌ Gaps
- No firewall or hub deployed
- IDPS not configured (policy supports it but unused)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Fix dangling diagnostic ref | Remove or comment out `azurerm_monitor_diagnostic_setting` block until `azurerm_firewall` resource is added |
| High | No firewall resource | Add `azurerm_firewall` (Premium SKU, AZFW_VNet or AZFW_Hub mode) + `azurerm_virtual_hub` or VNet attachment |
| High | ThreatIntel should Deny | Change `threat_intelligence_mode = "Alert"` → `"Deny"` in firewall policy |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — Azure Firewall Premium is expensive |
| Medium | No rule collections | Add `azurerm_firewall_policy_rule_collection_group` with application and network rules |
| Low | No IDPS config | Add `intrusion_detection { mode = "Alert" }` block to firewall policy |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~37% | Initial assessment. Policy skeleton present; firewall and hub resources absent. Dangling diagnostic ref needs fixing. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Azure Firewall Premium is one of the most expensive Azure resources — budget alerts are critical before deploying.
- `ThreatIntelligenceMode = "Deny"` is the recommended production setting; "Alert" is appropriate only for initial baseline period.
- The `azurerm_firewall_manager_firewall_policy` Log Analytics integration on the policy itself (not the firewall) is a good practice for policy-level logging.
