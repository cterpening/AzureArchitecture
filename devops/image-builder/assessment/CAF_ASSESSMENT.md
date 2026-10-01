# CAF Assessment — devops/image-builder

**Date:** 2026-10-02
**Score:** ~28%
**Reference:** https://learn.microsoft.com/en-us/azure/virtual-machines/image-builder-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | No image builder template; no Shared Image Gallery |
| Security | ❌ | No UAI — required by Azure Image Builder; broken reference |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ⚠️ | LAW provisioned; `required_version` set; consistent tags |
| Performance Efficiency | ❌ | No image template or distribute block configured |

---

## Strengths

- Log Analytics Workspace provisioned
- `required_version` constraint set
- Tag block applied consistently

---

## Gaps

- Stub — `azurerm_image_builder_template` not declared; reference in config is broken — **will fail `terraform plan`**
- No `azurerm_user_assigned_identity` — **UAI is required by Azure Image Builder service**
- No Shared Image Gallery or image definition
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add User-Assigned Identity | `azurerm_user_assigned_identity` — **mandatory for Azure Image Builder**; assign `Contributor` on staging RG |
| Critical | Add Image Builder Template | `azurerm_image_builder_template` with `distribute` block (Shared Image Gallery target) |
| High | Add Shared Image Gallery | `azurerm_shared_image_gallery` + `azurerm_shared_image` for image versioning |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Wire diagnostics to LAW | Add `azurerm_monitor_diagnostic_setting` once image builder resource is present |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
