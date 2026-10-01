# CAF Assessment — devops/deployment-environments

**Date:** 2026-10-02
**Score:** ~32%
**Reference:** https://learn.microsoft.com/en-us/azure/deployment-environments/overview-what-is-azure-deployment-environments

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Dev Center resource not declared; broken reference |
| Security | ❌ | No managed identity; no private endpoint |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ⚠️ | LAW provisioned; diagnostic settings wired; CAF tags present |
| Performance Efficiency | ❌ | No environment type or project declared |

---

## Strengths

- Log Analytics Workspace provisioned
- Diagnostic settings wired (though target resource is broken)
- Full CAF tag set applied

---

## Gaps

- Stub — `azurerm_dev_center` resource is not declared; diagnostic setting reference is broken — **will fail `terraform plan`**
- No managed identity
- No private endpoint or network connection
- No environment type or project configured
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add Dev Center resource | `azurerm_dev_center` with `identity { type = "SystemAssigned" }` |
| Critical | Add Dev Center Project | `azurerm_dev_center_project` linked to dev center |
| Critical | Add Environment Type | `azurerm_dev_center_environment_type` for each target environment |
| High | Add managed identity | `azurerm_user_assigned_identity` or `SystemAssigned` on dev center |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Add network connection | `azurerm_dev_center_dev_box_definition` network connection for private VNet access |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
