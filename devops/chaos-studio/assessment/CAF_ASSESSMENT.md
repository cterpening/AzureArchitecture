# CAF Assessment — devops/chaos-studio

**Date:** 2026-10-02
**Score:** ~28%
**Reference:** https://learn.microsoft.com/en-us/azure/chaos-studio/chaos-studio-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | No chaos experiment or capability declared; broken references |
| Security | ❌ | UAI references wrong RG (`.main` vs `.this`) — broken |
| Cost Optimization | ❌ | No budget alert; chaos experiments create real resource failures |
| Operational Excellence | ⚠️ | LAW deployed; `required_version` set; intent present but incomplete |
| Performance Efficiency | ❌ | No experiment, target, or capability to exercise |

---

## Strengths

- User-assigned managed identity provisioned
- Log Analytics Workspace deployed
- `required_version` constraint set
- Full CAF tag set applied

---

## Gaps

- `azurerm_chaos_studio_experiment` and `azurerm_chaos_studio_capability` are absent — stub only
- UAI references `azurerm_resource_group.main` — **broken, will fail `terraform plan`**
- Diagnostic target resource is undeclared (broken reference)
- No budget alert — chaos experiments may trigger downstream cost spikes

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Fix `.main` → `.this` broken references | Replace all `azurerm_resource_group.main` with `azurerm_resource_group.this` throughout the module |
| High | Add Chaos Studio resources | `azurerm_chaos_studio_target` + `azurerm_chaos_studio_capability` + `azurerm_chaos_studio_experiment` |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` — **high priority** due to downstream cost impact of failed resources |
| Medium | Wire UAI to experiment | Assign UAI to `azurerm_chaos_studio_experiment` identity block |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
