# CAF Assessment — devops/azure-monitor-logs

**Date:** 2026-10-02
**Score:** ~42%
**Reference:** https://learn.microsoft.com/en-us/azure/azure-monitor/logs/log-analytics-workspace-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Broken references will cause plan failure |
| Security | ❌ | No private endpoint for LAW; UAI reference broken |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ⚠️ | 90-day retention; solutions pre-configured; OMS solutions are legacy |
| Performance Efficiency | ⚠️ | `workspace_customer_id` output present for agent onboarding |

---

## Strengths

- 90-day retention configured on Log Analytics Workspace
- `ContainerInsights` and `VMInsights` solutions pre-configured
- `workspace_customer_id` output exposed for agent onboarding workflows

---

## Gaps

- UAI references `azurerm_resource_group.main` — **broken, will fail `terraform plan`**
- Diagnostic setting references `.main` — **broken, will fail `terraform plan`**
- No private endpoint for LAW (Azure Monitor Private Link Scope not configured)
- `azurerm_log_analytics_solution` resources are legacy OMS solutions
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Fix UAI resource group reference | Change `azurerm_resource_group.main` → `azurerm_resource_group.this` |
| Critical | Fix diagnostic setting reference | Change `.main` → `.this` on target resource reference |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Add Azure Monitor Private Link Scope | `azurerm_monitor_private_link_scope` + scoped service + private endpoint for LAW |
| Low | Migrate from OMS solutions | Replace `azurerm_log_analytics_solution` with Data Collection Rules (`azurerm_monitor_data_collection_rule`) |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
