# CAF Assessment — devops/monitor-workbooks

**Date:** 2026-10-02
**Score:** ~28%
**Reference:** https://learn.microsoft.com/en-us/azure/azure-monitor/visualize/workbooks-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Workbook and LAW not declared; broken refs |
| Security | ⚠️ | UAI provisioned; `required_version` set |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ❌ | Stub — workbook resource not declared; broken reference |
| Performance Efficiency | ❌ | No Application Insights; no alert rules |

---

## Strengths

- User-assigned managed identity provisioned
- `required_version` constraint set
- Tag block applied consistently

---

## Gaps

- Stub — `azurerm_application_insights_workbook` and LAW not declared; references are broken — **will fail `terraform plan`**
- No Application Insights resource
- No alert rules
- Workbook not wired to LAW via `resource_id`
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add workbook resource | `azurerm_application_insights_workbook` with `serialized_data` (JSON workbook definition) |
| High | Add Log Analytics Workspace | `azurerm_log_analytics_workspace` as the data source |
| High | Add Application Insights | `azurerm_application_insights` in workspace-based mode |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Wire workbook to LAW | Set `resource_id` on workbook to reference LAW resource ID |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
