# CAF Assessment — devops/azure-monitor-baseline

**Date:** 2026-10-02
**Score:** ~68%
**Reference:** https://learn.microsoft.com/en-us/azure/azure-monitor/overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ⚠️ | LAW + App Insights always deployed; no private endpoint for either |
| Security | ⚠️ | UAI declared but not attached to any resource |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ✅ | Workspace-linked App Insights; metric + log-based scheduled query alerts; parameterised thresholds |
| Performance Efficiency | ✅ | Action group wired; 5xx log-based alert and metric alert both present |

---

## Strengths

- Workspace-linked Application Insights (not classic mode)
- Metric alert and scheduled query alert (5xx log-based) both wired to action group
- Alert thresholds exposed as parameterised variables
- LAW and Application Insights always deployed as baseline
- Full CAF tag set applied

---

## Gaps

- No budget alert
- UAI is declared but not attached to any resource (orphaned)
- No private endpoint for LAW or Application Insights
- Metric alert scoped to resource group level — may miss resource types not discovered via RG scope

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Attach or remove UAI | Either attach `azurerm_user_assigned_identity` to a resource (e.g. action group) or remove the orphaned declaration |
| Medium | Scope metric alerts more precisely | Target specific resource types using `target_resource_type` and `target_resource_location` on `azurerm_monitor_metric_alert` |
| Low | Add Azure Monitor Private Link Scope | `azurerm_monitor_private_link_scope` + `azurerm_monitor_private_link_scoped_service` to lock down LAW ingestion |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
