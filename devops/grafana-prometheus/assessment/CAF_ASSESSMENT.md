# CAF Assessment — devops/grafana-prometheus

**Date:** 2026-10-02
**Score:** ~22%
**Reference:** https://learn.microsoft.com/en-us/azure/managed-grafana/overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Grafana, Prometheus, and LAW all missing or broken |
| Security | ❌ | No managed identity; no private endpoint |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ❌ | Near-empty stub; broken resource references throughout |
| Performance Efficiency | ❌ | No Grafana or Prometheus resource to configure |

---

## Strengths

- Provider version pinned
- `required_version` constraint set
- Tag block present on resource group

---

## Gaps

- Near-empty stub — `azurerm_dashboard_grafana`, `azurerm_monitor_workspace` (Prometheus), and LAW all missing or have broken references
- No managed identity
- No RBAC role assignments (e.g. Monitoring Reader)
- No private endpoint
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add Grafana resource | `azurerm_dashboard_grafana` with `identity { type = "SystemAssigned" }` |
| Critical | Add Prometheus (Monitor Workspace) | `azurerm_monitor_workspace` linked to Grafana via `azure_monitor_workspace_integrations` |
| Critical | Fix all broken resource references | Audit and correct every `.main` reference to `.this` |
| High | Add RBAC role assignments | `azurerm_role_assignment` for `Monitoring Reader` on subscription/resource group scope |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| High | Add Log Analytics Workspace | `azurerm_log_analytics_workspace` for log ingestion alongside metrics |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
