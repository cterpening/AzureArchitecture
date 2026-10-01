# CAF Assessment — AKS Fleet Manager

**Last assessed:** 2026-10-02
**Pattern:** `compute/aks-fleet-manager/`
**Source:** https://learn.microsoft.com/en-us/azure/kubernetes-fleet/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 19/30 checks passed (~63%)

---

## Reliability

### ✅ Compliant
- Fleet Manager with multi-cluster member enrollment via `for_each`
- Diagnostic settings on Fleet Manager to Log Analytics
- User-assigned managed identity created

### ❌ Gaps
- Hub profile uses public DNS prefix only — no private cluster for Fleet hub
- Member cluster IDs passed as variables (actual clusters not provisioned in this pattern)
- No availability zone configuration on Fleet Manager

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- No private cluster configuration for Fleet hub
- UAI created but RBAC role assignments absent (no explicit `azurerm_role_assignment`)
- Member clusters not provisioned — their security posture unknown
- No network isolation for Fleet hub

---

## Cost Optimization

### ✅ Compliant
- Fleet Manager is low-cost (charged on member cluster count)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Member clusters not provisioned — total cost unknown

---

## Operational Excellence

### ✅ Compliant
- `for_each` enrollment of member clusters (scalable pattern)
- Diagnostic settings on Fleet Manager
- All 6 CAF tags present

### ❌ Gaps
- No RBAC role assignments for UAI
- No monitor alert for fleet update failures

---

## Performance Efficiency

### ✅ Compliant
- Fleet Manager enables centralized update orchestration across multiple clusters (reduces operational overhead)

### ❌ Gaps
- No member clusters defined in pattern — performance distribution unknown
- No cluster update strategy (canary/progressive rollout) configured

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No RBAC assignments | Add `azurerm_role_assignment` for UAI (Fleet Contributor or custom role) |
| Medium | No private hub | Add hub profile with private cluster configuration |
| Medium | No update strategy | Document or add cluster update run strategy for progressive rollout |
| Low | No alerting | Add `azurerm_monitor_metric_alert` for fleet update failures |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% | Initial assessment. Fleet topology correctly defined; member clusters and RBAC assignments are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
