# CAF Assessment — PIM with Conditional Access

**Last assessed:** 2026-10-02
**Pattern:** `security/pim-conditional-access/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

The scores and proposed remediations below capture the October assessment. The December 9 implementation uses AzureAD 3.10.x and an Indexed Deny assignment on the starter resource group. Current template capabilities, tenant licensing and migration steps are in the [deployment guide](../README.md).

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 12/24 total checks passed (~50%)

---

## Reliability

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` with configurable `var.log_retention_days` (default 90) — retention period is parameterised for environment-specific tuning
- `azurerm_monitor_diagnostic_setting.subscription_diag` captures `Administrative`, `Security`, `Policy`, and `Alert` activity log categories at subscription scope — broad operational visibility

### ❌ Gaps
- `azurerm_user_assigned_identity.main` references `local.tags` which is not defined in this file — the identity block is a broken stub that will fail at `terraform plan`
- No `azurerm_management_lock` on the resource group — resources including security groups can be accidentally deleted
- No `azuread_conditional_access_policy` resource defined — the pattern's primary deliverable (Conditional Access integration) is entirely absent

---

## Security

### ✅ Compliant
- `azuread_group.privileged_admins` with `security_enabled = true` — group intended for PIM role eligibility
- `azurerm_role_assignment.readonly_reader` scopes `Reader` role to the resource group, not subscription — least-privilege scope
- `azurerm_policy_definition.require_environment_tag` with `effect = "Deny"` enforces governance guardrails at the resource group level

### ❌ Gaps
- No `azuread_conditional_access_policy` — no MFA enforcement, sign-in risk policy, device compliance requirement, or location-based access control is deployed
- `azurerm_user_assigned_identity.main` references undeclared `local.tags` — the resource is not deployable as written
- No Key Vault defined — no secrets management for PIM notification credentials or break-glass credentials
- No private endpoint for the Log Analytics workspace — subscription activity log data transits public internet
- No `azuread_privileged_access_group_eligibility_schedule` or equivalent — the `privileged_admins` group has no actual PIM role eligibility assignment

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` — pay-per-use, appropriate for variable activity log volumes

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add a budget alert at ≥80% threshold
- `var.log_retention_days` defaults to 90 days at full PerGB2018 pricing — no Archive tiering for cost reduction on older data
- `random_string.suffix` generates a new suffix on every fresh `terraform apply` if `var.resource_suffix` is left empty — can cause unintended resource replacement and wasted spend

---

## Operational Excellence

### ✅ Compliant
- `azurerm_policy_definition.require_environment_tag` + `azurerm_resource_group_policy_assignment.environment_tag` — policy enforcement deployed and assigned
- Variable validation on `var.project_name` (regex + length) and `var.environment` (allowed values) — prevents misconfigured deployments
- Five outputs exported: `resource_group_name`, `privileged_admins_group_id`, `readonly_users_group_id`, `policy_definition_id`, `log_analytics_workspace_id`
- Subscription-level diagnostic setting captures four activity log categories in a single resource

### ❌ Gaps
- `azurerm_user_assigned_identity.main` references `local.tags` (undefined) instead of `local.common_tags` — copy-paste error that will cause `terraform plan` to fail

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` uses `PerGB2018` — scales automatically with ingestion
- `random_string.suffix` ensures unique resource names — prevents naming collision in multi-environment deployments

### ❌ Gaps
- No Conditional Access policy — without CA, PIM activation is unguarded; high-privilege activation latency and MFA challenge flow cannot be tuned
- No Log Analytics commitment tier evaluation — if subscription activity log volume is consistently high (>100 GB/day), a capacity reservation may reduce cost and improve ingestion predictability

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No `azuread_conditional_access_policy` | Add CA policy requiring MFA + compliant device for PIM-eligible group at activation; target `grp-*-privileged-admins` | [ ] |
| High | `azurerm_user_assigned_identity.main` broken reference | Change `local.tags` to `local.common_tags` to match the defined local | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No PIM eligibility assignment | Add `azuread_privileged_access_group_eligibility_schedule` assigning `azuread_group.privileged_admins` to the target role | [ ] |
| Medium | No Key Vault | Add `azurerm_key_vault` with `public_network_access_enabled = false` for break-glass credential storage | [ ] |
| Medium | No private endpoint for Log Analytics | Add `azurerm_private_endpoint` for `oms` sub-resource | [ ] |
| Medium | No resource lock | Add `azurerm_management_lock` (`CanNotDelete`) on `azurerm_resource_group.main` | [ ] |
| Low | `random_string.suffix` drift risk | Always supply `var.resource_suffix` in CI/CD; document this in README | [ ] |
| Low | No Log Analytics archive tiering | Enable Basic Logs or Archive tier for data older than 30 days to reduce retention cost | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The pattern name implies Conditional Access integration but no `azuread_conditional_access_policy` resource exists — this is the most critical gap. The `azuread` provider (v2.x) fully supports CA policy management including grant controls, session controls, named locations, and sign-in risk levels.
- `azuread_conditional_access_policy` requires `ConditionalAccessPolicy.ReadWrite.All` Graph API permission for the service principal running Terraform. Ensure the CI/CD identity has this permission before adding the resource.
- The `azuread_group.privileged_admins` group description says "eligible for Contributor via PIM" but no actual PIM eligibility schedule is deployed — this is documentation without implementation. The `azuread` provider ≥ 2.47 supports `azuread_privileged_access_group_eligibility_schedule`.
- `local.tags` vs `local.common_tags` discrepancy at line 228 is a hard blocker — fix before any deployment attempt.
