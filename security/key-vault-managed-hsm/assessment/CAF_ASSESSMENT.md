# CAF Assessment — Key Vault Managed HSM

**Last assessed:** 2026-10-02
**Pattern:** `security/key-vault-managed-hsm/`
**Source:** https://learn.microsoft.com/en-us/azure/key-vault/managed-hsm/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 checks |
| Security | ✅ Compliant | 5/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ✅ Compliant | 5/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 20/24 total checks passed (~83%)

---

## Reliability

### ✅ Compliant
- `azurerm_key_vault.main` with `purge_protection_enabled = true` and `soft_delete_retention_days = 90` — deleted keys survive 90 days; no accidental permanent deletion
- `azurerm_key_vault_managed_hardware_security_module.main` with `purge_protection_enabled = true` and `soft_delete_retention_days = 90` — HSM equally protected
- `azurerm_monitor_diagnostic_setting.kv_diag` captures both `AuditEvent` and `AzurePolicyEvaluationDetails` log categories plus `AllMetrics` — comprehensive Key Vault observability
- `azurerm_user_assigned_identity.app` provides stable identity for application access regardless of key rotation

### ❌ Gaps
- No `azurerm_monitor_metric_alert` on Key Vault availability, latency, or saturation metrics — no automated alerting on vault health

---

## Security

### ✅ Compliant
- `rbac_authorization_enabled = true` on `azurerm_key_vault.main` — access policies replaced with Azure RBAC; least-privilege model enforced
- `azurerm_role_assignment.app_secrets_user` grants `Key Vault Secrets User` (read-only secrets) to the app identity — least-privilege
- `azurerm_role_assignment.deployer_admin` grants `Key Vault Administrator` to the current deployer via `data.azurerm_client_config.current.object_id` — no hard-coded principal IDs
- `azurerm_key_vault_managed_hardware_security_module.main` deployed conditionally (`count = var.deploy_managed_hsm ? 1 : 0`) with `purge_protection_enabled = true` — FIPS 140-2 Level 3 key storage available when needed
- Diagnostic settings capture `AuditEvent` logs — every key access, create, and delete is logged

### ❌ Gaps
- No private endpoint for `azurerm_key_vault.main` — Key Vault is reachable from public internet; `network_acls` block not configured

---

## Cost Optimization

### ✅ Compliant
- Managed HSM deployed conditionally (`var.deploy_managed_hsm = false` by default) — avoids ~$1.60/hour HSM cost unless explicitly opted in
- Log Analytics uses `PerGB2018` with configurable retention (default 90 days)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- Key Vault standard SKU (`sku_name = "standard"`) does not support HSM-backed keys for the soft key vault; no guidance on when to use `premium` SKU vs Managed HSM

---

## Operational Excellence

### ✅ Compliant
- Input validation on `project_name` (lowercase alphanumeric, max 14) and `environment` (allowed values)
- `random_string.suffix` prevents naming collisions; `resource_suffix` override supported for CI/CD pipelines
- Comprehensive outputs: `resource_group_name`, `key_vault_id`, `key_vault_uri`, `app_identity_client_id`, `managed_hsm_uri` (conditional), `log_analytics_workspace_id`
- `provider "azurerm" { features { key_vault { ... } } }` block correctly sets `purge_soft_delete_on_destroy = false` and `recover_soft_deleted_key_vaults = true` — production-safe provider configuration
- `common_tags` uses `merge()` pattern supporting override via `var.tags`

### ❌ Gaps
- None — operational excellence fully addressed

---

## Performance Efficiency

### ✅ Compliant
- Key Vault standard tier supports 2,000 transactions per 10 seconds for keys/secrets/certificates — adequate for most workloads
- Managed HSM (`Standard_B1`) supports up to 250 RSA-2048 operations/second — appropriate for high-throughput crypto workloads
- Log Analytics `PerGB2018` scales with audit log volume
- Diagnostic settings target Key Vault directly at resource level — no performance overhead on the application path

### ❌ Gaps
- None

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No network ACLs on Key Vault | Add `network_acls { bypass = "AzureServices"; default_action = "Deny"; ip_rules = [...] }` to `azurerm_key_vault.main` | [ ] |
| High | No private endpoint | Add `azurerm_private_endpoint` for `azurerm_key_vault.main` and disable public network access | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No Key Vault availability alert | Add `azurerm_monitor_metric_alert` on `Availability` metric for the vault | [ ] |
| Low | No SKU guidance | Add README note documenting when to upgrade `sku_name` to `"premium"` vs enabling Managed HSM | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~83% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the highest-scoring pattern in the security group. The RBAC model, soft-delete/purge protection, and conditional Managed HSM deployment are all correctly implemented.
- Managed HSM (`Standard_B1`) costs approximately $1.60/hour (~$1,150/month) when enabled; the `var.deploy_managed_hsm = false` default appropriately gates this cost.
- `azurerm_key_vault_managed_hardware_security_module` requires activating the HSM after deployment (a separate key ceremony step using `az keyvault security-domain download`); this is not automatable via Terraform and must be documented in a runbook.
- The `Key Vault Administrator` role assignment to the current deployer's `object_id` is convenient but creates a persistent privileged access grant; consider scoping to a dedicated provisioning service principal and removing post-deployment in production.
