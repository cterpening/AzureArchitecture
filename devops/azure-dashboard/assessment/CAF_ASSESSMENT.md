# CAF Assessment — devops/azure-dashboard

**Date:** 2026-10-02
**Score:** ~25%
**Reference:** https://learn.microsoft.com/en-us/azure/azure-portal/azure-portal-dashboards

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Broken references will cause plan failure |
| Security | ❌ | UAI references nonexistent `.main` RG |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ❌ | Diagnostic setting targets wrong resource type and broken ref |
| Performance Efficiency | ❌ | No meaningful dashboard configuration; stub only |

---

## Strengths

- Log Analytics Workspace provisioned
- Full CAF tag set applied to resource group
- Resource group deployed successfully

---

## Gaps

- Diagnostic setting targets `azurerm_portal_dashboard.main` — **wrong resource type and broken reference** — will fail `terraform plan`
- UAI references `azurerm_resource_group.main` which does not exist
- LAW references `azurerm_resource_group.main` which does not exist
- No budget alert
- Dashboard has no meaningful tile or widget configuration

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Fix all `.main` references | Replace every `azurerm_resource_group.main` → `azurerm_resource_group.this` throughout the module |
| Critical | Fix or remove broken diagnostic setting | Correct resource type; if `azurerm_portal_dashboard` diagnostics are unsupported, remove the setting |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Add meaningful dashboard content | Populate `dashboard_properties` JSON with at least LAW query tiles and metric tiles |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
