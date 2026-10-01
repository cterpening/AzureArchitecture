# CAF Assessment — Managed Identity Federation

**Last assessed:** 2026-10-02
**Pattern:** `security/managed-identity-federation/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ❌ Non-compliant | 1/5 checks |
| Security | ❌ Non-compliant | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 2/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ❌ Non-compliant — 8/24 total checks passed (~33%)

---

## Reliability

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` deployed with `PerGB2018` SKU — observability baseline present

### ❌ Gaps
- `azurerm_user_assigned_identity.main` is referenced in `azurerm_monitor_diagnostic_setting.main` but is **not defined** in this file — the pattern is a stub missing the core managed identity resource
- No federated identity credential (`azurerm_federated_identity_credential`) defined — the pattern's primary deliverable is absent
- No `azurerm_role_assignment` scoping the managed identity to least-privilege roles
- No resource locks (`azurerm_management_lock`) on the resource group or identity resources

---

## Security

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.main` targets `azurerm_user_assigned_identity.main` with `allLogs` + `AllMetrics` — audit trail defined (though the identity itself is missing)
- `azurerm_log_analytics_workspace.main` present for log aggregation

### ❌ Gaps
- `azurerm_user_assigned_identity.main` is referenced but **not declared** — the managed identity resource is missing entirely
- No `azurerm_federated_identity_credential` resource — the federation trust between the identity and an external OIDC issuer (e.g., GitHub Actions, AKS workload identity) is not configured
- No Key Vault integration — no secrets, certificates, or key references associated with the identity
- No RBAC role assignment limiting the identity's scope to specific resources or resource groups
- No private endpoint for the Log Analytics workspace

---

## Cost Optimization

### ✅ Compliant
- Log Analytics SKU is `PerGB2018` — pay-per-use, appropriate for variable ingestion

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add a budget alert at ≥80% threshold
- `retention_in_days = 30` is the minimum for Log Analytics; acceptable but may incur re-ingestion costs for compliance use cases that need longer retention elsewhere
- No tagging strategy enforced via policy — cost allocation by workload/team not enforceable

---

## Operational Excellence

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` provides centralised log aggregation
- Tags applied to both the resource group and Log Analytics workspace via `local.tags`

### ❌ Gaps
- No `azurerm_federated_identity_credential` — the pattern's primary operational artefact is missing; no deployment is functionally complete
- `required_version` constraint is present (`>= 1.3.0`) but no upper bound — consider `~> 1.3` or a specific lock
- No outputs defined — consumers of this module have no way to reference the identity's `client_id`, `principal_id`, or workspace ID

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` uses `PerGB2018` — scales with ingestion volume
- Diagnostic settings capture `AllMetrics` — latency and throughput signals available

### ❌ Gaps
- No workload-level scaling configuration — managed identity itself is stateless, but downstream resources consuming it are not defined
- Log Analytics `retention_in_days = 30` may force early roll-off for high-volume audit environments; no archive policy to cold storage

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | `azurerm_user_assigned_identity.main` not declared | Add the resource block with `name`, `resource_group_name`, `location`, `tags` | [ ] |
| High | No `azurerm_federated_identity_credential` | Add resource referencing the UAI, target `issuer`, `subject`, and `audience` for each external OIDC consumer | [ ] |
| High | No `azurerm_role_assignment` | Assign least-privilege built-in role (e.g., `Reader` or specific data-plane role) scoped to the target resource | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No outputs | Export `client_id`, `principal_id`, `tenant_id`, and `log_analytics_workspace_id` | [ ] |
| Medium | No Key Vault | Add `azurerm_key_vault` if the identity needs to access secrets, with `public_network_access_enabled = false` | [ ] |
| Medium | No private endpoint for Log Analytics | Add `azurerm_private_endpoint` targeting the `oms` sub-resource of the workspace | [ ] |
| Low | No resource locks | Add `azurerm_management_lock` (`CanNotDelete`) on the resource group | [ ] |
| Low | No upper-bound Terraform version | Tighten `required_version` to `~> 1.3` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~33% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `main.tf` is a partial stub: `azurerm_user_assigned_identity.main` is referenced by the diagnostic setting but never declared. The federated identity credential — the entire purpose of this pattern — is also absent. This pattern requires significant implementation work before it is deployable.
- `azurerm_federated_identity_credential` requires Terraform AzureRM provider ≥ 3.40.0; pin the version constraint accordingly once the resource is added.
- Federated credentials are free; cost impact is limited to Log Analytics ingestion and any downstream resources the identity is assigned to.
