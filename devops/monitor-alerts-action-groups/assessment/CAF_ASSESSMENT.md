# CAF Assessment — devops/monitor-alerts-action-groups

**Date:** 2026-10-02
**Score:** ~28%
**Reference:** https://learn.microsoft.com/en-us/azure/azure-monitor/alerts/action-groups

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | No action group or alert rules declared |
| Security | ⚠️ | UAI provisioned; `required_version` set |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ❌ | Stub — action group resource not declared; broken ref |
| Performance Efficiency | ❌ | No LAW; no alert rules to trigger on |

---

## Strengths

- User-assigned managed identity provisioned
- `required_version` constraint set
- Tag block present
- Diagnostic intent present in configuration

---

## Gaps

- Stub — `azurerm_monitor_action_group` not declared; reference is broken — **will fail `terraform plan`**
- No alert rules of any kind (metric, log, or activity log)
- No Log Analytics Workspace in this module
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add action group | `azurerm_monitor_action_group` with `email_receiver` and `webhook_receiver` blocks |
| High | Add metric alert examples | `azurerm_monitor_metric_alert` for CPU, memory, and error rate thresholds |
| High | Add Log Analytics Workspace | `azurerm_log_analytics_workspace` as the log ingestion target |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
