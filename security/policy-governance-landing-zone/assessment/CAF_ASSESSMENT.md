# CAF Assessment — Policy Governance Landing Zone

**Last assessed:** 2026-10-02
**Pattern:** `security/policy-governance-landing-zone/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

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
- `azurerm_log_analytics_workspace.main` deployed — policy compliance events have an observability destination
- `azurerm_policy_set_definition.caf_baseline` bundles tag enforcement and location restriction into a single initiative — consistent enforcement across resources

### ❌ Gaps
- `azurerm_user_assigned_identity.main` references `local.tags` which is **not defined** in this file (the local is named `local.common_tags`) — will fail at `terraform plan`
- `azurerm_monitor_diagnostic_setting.main` targets `azurerm_policy_assignment.main` which **does not exist** in this file — the diagnostic setting is a broken stub
- No `azurerm_management_lock` on the resource group — policy assignments themselves could be accidentally deleted

---

## Security

### ✅ Compliant
- `azurerm_policy_definition.require_tags` enforces six mandatory CAF tags with `effect = "Deny"` — prevents untagged resource creation
- `azurerm_policy_definition.allowed_locations` restricts deployments to approved regions (`eastus`, `eastus2`, `westeurope`, `northeurope`) with `effect = "Deny"`
- `azurerm_resource_group_policy_assignment.caf_baseline` assigns the initiative at resource group scope — governance guardrails active immediately

### ❌ Gaps
- `azurerm_user_assigned_identity.main` is a broken reference stub — not deployable and provides no security value until fixed
- `azurerm_monitor_diagnostic_setting.main` targets a non-existent resource (`azurerm_policy_assignment.main`) — policy compliance audit trail is not actually wired up
- No private endpoint for the Log Analytics workspace — compliance event data transits public internet
- No Key Vault defined — no secrets management for any governance automation credentials
- Policy assignments are scoped to the resource group, not the subscription or management group — policies do not protect other resource groups in the same subscription

---

## Cost Optimization

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` uses `PerGB2018` — pay-per-use, appropriate for policy event volumes

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add a budget alert at ≥80% threshold
- `var.log_retention_days` defaults to 30 days — adequate for cost control but insufficient for policy compliance audit requirements; consider 90 days minimum
- No lifecycle management for any storage archival of policy compliance snapshots

---

## Operational Excellence

### ✅ Compliant
- `azurerm_policy_set_definition.caf_baseline` combines two policy definitions into a reusable initiative — promotes reuse across assignments
- Variable validation on `var.project_name` (length ≤ 12, lowercase alphanumeric) and `var.environment` (allowed values) — prevents misconfigured deployments
- Five outputs defined: `resource_group_name`, `policy_set_id`, `require_tags_policy_id`, `allowed_locations_policy_id`, `log_analytics_workspace_id`
- `DataClassification = "Internal"` included in tags and enforced by policy — data governance baseline

### ❌ Gaps
- `azurerm_user_assigned_identity.main` references `local.tags` (undefined; should be `local.common_tags`) — hard blocker for deployment
- No `prevent_deletion_if_contains_resources = true` in the `resource_group` features block — the pattern explicitly sets this to `false`, which reduces protection in production environments

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` scales automatically with `PerGB2018`
- `azurerm_policy_set_definition.caf_baseline` is parameterised (`allowedLocations`) — can be reused across environments without duplication

### ❌ Gaps
- Policy assignments are resource-group-scoped — evaluating compliance for large resource groups with many resources may be slow; consider management-group scope with exemptions
- No Azure Policy compliance scan schedule configured — compliance state may be stale between deployments

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | `local.tags` reference in UAI | Change `local.tags` to `local.common_tags` at line 237 | [ ] |
| High | `azurerm_monitor_diagnostic_setting.main` broken target | Remove or replace `azurerm_policy_assignment.main` reference; route to `azurerm_log_analytics_workspace.main` with a valid target resource | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Policy scoped to RG only | Promote `azurerm_resource_group_policy_assignment.caf_baseline` to `azurerm_subscription_policy_assignment` or management-group level for broader coverage | [ ] |
| Medium | No private endpoint for Log Analytics | Add `azurerm_private_endpoint` targeting `oms` sub-resource | [ ] |
| Medium | `log_retention_days` default too low | Increase default from 30 to 90 days for policy compliance audit adequacy | [ ] |
| Medium | No resource lock | Add `azurerm_management_lock` (`CanNotDelete`) on `azurerm_resource_group.main` | [ ] |
| Medium | `prevent_deletion_if_contains_resources = false` | Change to `true` in the `features {}` block for production deployments | [ ] |
| Low | No Key Vault | Add `azurerm_key_vault` for governance automation credential storage | [ ] |
| Low | No policy compliance scan | Document or script a `az policy state trigger-scan` call post-deployment to refresh compliance state | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `azurerm_user_assigned_identity.main` and `azurerm_monitor_diagnostic_setting.main` blocks at lines 233–253 appear to be a boilerplate append inconsistent with the rest of the file. The identity references `local.tags` (undefined) and the diagnostic setting references `azurerm_policy_assignment.main` (undefined). Both blocks must be fixed or removed before the pattern is deployable.
- `prevent_deletion_if_contains_resources = false` was likely set for easier sandbox teardown. Add an environment guard (`var.environment == "prod"`) to conditionally enable this in production.
- The `allowed_locations` policy default includes four regions. For multi-national deployments, expose this as a variable rather than a hardcoded default.
- Policy assignments at resource group scope do not protect other resource groups in the subscription. For a true landing zone governance pattern, this should target the subscription or management group using `azurerm_subscription_policy_assignment` or `azurerm_management_group_policy_assignment`.
