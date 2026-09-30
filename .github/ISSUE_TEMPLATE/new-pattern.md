---
name: New pattern proposal
about: Propose adding a new Azure architecture pattern to the catalog
title: "feat(<category>): add <slug> pattern"
labels: ["new-pattern", "needs-triage"]
assignees: []
---

## Pattern details

| Field | Value |
|---|---|
| **Slug** | `<category>/<slug>` |
| **Display name** | |
| **Origin** | `azure-architecture-center` / `custom` |
| **Source URL** | |

## Why this pattern belongs here

<!-- What problem does it solve? Who would use it? -->

## Architecture summary

<!-- One paragraph describing the key Azure resources and how they interact. -->

## Proposed Terraform resources

<!-- List the main `azurerm_*` resources this pattern would deploy. -->

- `azurerm_resource_group`
- 

## CAF compliance plan

- [ ] All 6 mandatory tags in `locals` block
- [ ] Managed identity (`SystemAssigned` or `azurerm_user_assigned_identity`)
- [ ] `azurerm_log_analytics_workspace` + `azurerm_monitor_diagnostic_setting`
- [ ] `assessment/CAF_ASSESSMENT.md` written using template

## Checklist before submitting PR

- [ ] `scripts/caf-scan.ps1` passes ✅ for this pattern
- [ ] `terraform fmt` run on all `.tf` files
- [ ] Entry added to `catalog/azure-architecture-catalog.yaml`
- [ ] `README.md` and `ARCHITECTURE.md` written
- [ ] No hardcoded secrets, subscription IDs, or tenant IDs
