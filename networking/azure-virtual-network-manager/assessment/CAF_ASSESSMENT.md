# CAF Assessment — Azure Virtual Network Manager

**Last assessed:** 2026-10-02
**Pattern:** `networking/azure-virtual-network-manager/`
**Source:** https://learn.microsoft.com/en-us/azure/virtual-network-manager/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 2/6 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 12/29 checks passed (~41%)

---

## Reliability

### ✅ Compliant
- Network Manager scoped to subscription with Connectivity + SecurityAdmin access
- Dynamic subscription scoping via `data.azurerm_client_config`
- User-assigned managed identity created

### ❌ Gaps
- Diagnostic settings reference `azurerm_network_manager.main` but resource is declared as `.this` — **deployment blocker**
- No network groups defined — manager has no VNets to manage
- No connectivity or security admin configurations deployed

---

## Security

### ✅ Compliant
- SecurityAdmin scope enabled (allows centralized security policy push)
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- UAI not attached to network manager resource
- No network groups or security admin configurations — no policies enforced
- Scope is subscription-only (no management group scope for enterprise-wide governance)

---

## Cost Optimization

### ✅ Compliant
- Network Manager has no per-hour resource cost (billed on managed resources)
- Log Analytics on PerGB2018
- Minimal resource footprint

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Both Connectivity and SecurityAdmin access scopes enabled
- Dynamic subscription ID binding
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch — highest-priority fix
- No network groups, connectivity configs, or security admin configs — manager is a skeleton
- No deployment/commit workflow (network manager configurations require explicit deployment)

---

## Performance Efficiency

### ✅ Compliant
- Network Manager enables consistent policy across VNets without per-VNet configuration overhead

### ❌ Gaps
- No configurations deployed — performance benefit not realized
- No mesh or hub-spoke topology configured via connectivity configurations

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_network_manager.main` → `azurerm_network_manager.this` in diagnostic settings |
| High | No network groups | Add `azurerm_network_manager_network_group` and `azurerm_network_manager_static_member` (or dynamic membership query) |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No connectivity config | Add `azurerm_network_manager_connectivity_configuration` for hub-spoke or mesh topology |
| Medium | No security admin config | Add `azurerm_network_manager_admin_rule_collection` with baseline security rules |
| Low | Subscription-only scope | Consider management group scope for enterprise-wide network governance |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~41% | Initial assessment. Network Manager resource deployed but no groups, configs, or policies defined — skeleton pattern. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Network Manager configurations must be explicitly deployed (committed) after creation — this is a two-step process not captured in standard `terraform apply`.
- The SecurityAdmin scope is particularly powerful — it can override NSG rules on managed VNets, so security admin configs must be carefully designed before deployment.
