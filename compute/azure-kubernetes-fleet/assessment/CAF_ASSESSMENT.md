# CAF Assessment — Azure Kubernetes Fleet

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-kubernetes-fleet/`
**Source:** https://learn.microsoft.com/en-us/azure/kubernetes-fleet/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 16/28 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- Fleet Manager resource deployed
- User-assigned managed identity
- Diagnostic settings to Log Analytics

### ❌ Gaps
- Hub profile and member clusters not configured in this pattern variant
- No availability zone configuration
- No member cluster enrollment (`azurerm_kubernetes_fleet_member` absent)

---

## Security

### ✅ Compliant
- User-assigned managed identity
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- UAI RBAC role assignments absent
- No hub profile with private cluster configuration
- Member clusters not enrolled — their security posture unknown
- No network isolation

---

## Cost Optimization

### ✅ Compliant
- Fleet Manager itself is low-cost
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Member clusters not defined — total fleet cost unknown

---

## Operational Excellence

### ✅ Compliant
- Fleet Manager resource deployed
- Diagnostic settings on Fleet Manager
- All 6 CAF tags present

### ❌ Gaps
- No member cluster enrollment — fleet has no members
- No RBAC assignments for UAI

---

## Performance Efficiency

### ✅ Compliant
- Fleet Manager enables multi-cluster workload placement and update orchestration

### ❌ Gaps
- No member clusters enrolled — no actual fleet capability
- No update run strategy configured

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No member clusters | Add `azurerm_kubernetes_fleet_member` resources (use `for_each` over member cluster ID list) |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No RBAC assignments | Add `azurerm_role_assignment` for UAI (Fleet Contributor or equivalent) |
| Medium | No hub profile | Add hub profile with private DNS prefix and optionally private cluster |
| Low | No update strategy | Add `azurerm_kubernetes_fleet_update_run` for progressive rollout documentation |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. Fleet Manager provisioned; member enrollment and RBAC are primary gaps. Note: overlaps with compute/aks-fleet-manager — consider consolidating. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern (`compute/azure-kubernetes-fleet`) is very similar to `compute/aks-fleet-manager` — they deploy the same `azurerm_kubernetes_fleet_manager` resource. Consider consolidating into a single comprehensive Fleet pattern.
