# CAF Assessment — devops/azure-dev-box

**Date:** 2026-10-02
**Score:** ~30%
**Reference:** https://learn.microsoft.com/en-us/azure/dev-box/overview-what-is-microsoft-dev-box

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | No Dev Center, project, or definition deployed |
| Security | ❌ | No managed identity; no private networking |
| Cost Optimization | ❌ | No budget alert; Dev Box is expensive per hour |
| Operational Excellence | ⚠️ | Diagnostic intent present; LAW provisioned; `required_version` set |
| Performance Efficiency | ❌ | No Dev Box definition; no SKU or image configured |

---

## Strengths

- Log Analytics Workspace provisioned
- Diagnostic intent is present in configuration
- `required_version` constraint set
- Full CAF tag set applied

---

## Gaps

- Stub — `azurerm_dev_center`, `azurerm_dev_center_project`, and `azurerm_dev_box_definition` are all absent
- No managed identity configured
- No private endpoint or VNet network connection
- No budget alert — Dev Box accrues per-hour VM cost even when idle
- No auto-stop or schedule to limit cost exposure

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add Dev Center | `azurerm_dev_center` with identity block |
| Critical | Add Dev Center Project | `azurerm_dev_center_project` linked to dev center |
| Critical | Add Dev Box Definition | `azurerm_dev_box_definition` specifying image + SKU |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` — **priority is high** due to per-hour Dev Box cost |
| High | Add managed identity | `azurerm_user_assigned_identity` attached to dev center |
| Medium | Add network connection | `azurerm_dev_center_dev_box_definition` with VNet / network connection for private access |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
