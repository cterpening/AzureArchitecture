# CAF Assessment — Azure Firewall Premium

**Last assessed:** 2026-10-02
**Pattern:** `networking/firewall-premium/`
**Source:** https://learn.microsoft.com/en-us/azure/firewall/premium-features
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 1/6 |
| Security | ⚠️ Partial | 2/8 |
| Cost Optimization | ⚠️ Partial | 1/5 |
| Operational Excellence | ⚠️ Partial | 1/5 |
| Performance Efficiency | ⚠️ Partial | 1/5 |

**Overall:** ⚠️ Partial — 6/29 checks passed (~21%)

---

## Reliability

### ✅ Compliant
- User-assigned managed identity created
- `required_version >= 1.3.0` (current Terraform best practice)

### ❌ Gaps
- `main.tf` is a near-empty stub — `azurerm_firewall`, `azurerm_firewall_policy`, VNet, and subnets all absent
- No AzureFirewallSubnet (`/26` minimum) defined
- No Log Analytics workspace or diagnostic settings in `main.tf`

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- `required_version >= 1.3.0`

### ❌ Gaps
- Firewall Premium resource not deployed — IDPS, TLS inspection, URL filtering all absent
- No firewall policy with Premium features configured
- No VNet or AzureFirewallSubnet
- No diagnostic settings in `main.tf`
- All security benefits of Premium SKU unavailable

---

## Cost Optimization

### ✅ Compliant
- No resources deployed (zero cost in current state)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — Azure Firewall Premium is ~$1.25/hour + data processing
- No firewall defined — total cost unknown

---

## Operational Excellence

### ✅ Compliant
- UAI present for future resource integration

### ❌ Gaps
- Pattern is a stub — no firewall, no policy, no diagnostics

---

## Performance Efficiency

### ✅ Compliant
- Premium SKU supports IDPS, TLS inspection, and URL filtering for deep packet inspection

### ❌ Gaps
- No resources implemented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Pattern is a stub | Add `azurerm_virtual_network`, `azurerm_subnet` (`AzureFirewallSubnet`, `/26`), `azurerm_public_ip` (Standard Static), `azurerm_firewall_policy` (Premium SKU, ThreatIntel Deny), `azurerm_firewall` (Premium SKU) to `main.tf` |
| High | No diagnostics | Add `azurerm_log_analytics_workspace` + `azurerm_monitor_diagnostic_setting` for firewall (AzureFirewallApplicationRule, AzureFirewallNetworkRule, AllMetrics) |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — Firewall Premium is expensive |
| Medium | No rule collections | Add `azurerm_firewall_policy_rule_collection_group` with application and network rules |
| Medium | No IDPS | Add `intrusion_detection { mode = "Alert" }` block to firewall policy |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~21% | Initial assessment. Near-empty stub — firewall resource not implemented. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern overlaps with `networking/azure-firewall-manager` which has a firewall policy but also no deployed firewall. Consider consolidating.
- The `networking/virtual-wan-hub-spoke` pattern has an optional conditional firewall — use it as a reference for the firewall resource block.
- Azure Firewall Premium `AzureFirewallSubnet` must be at least `/26`.
