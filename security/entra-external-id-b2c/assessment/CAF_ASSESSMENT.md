# CAF Assessment — Entra External ID B2C

**Last assessed:** 2026-10-02
**Pattern:** `security/entra-external-id-b2c/`
**Source:** https://learn.microsoft.com/en-us/azure/active-directory-b2c/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ✅ Compliant | 5/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 5/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 17/24 total checks passed (~71%)

---

## Reliability

### ✅ Compliant
- `azurerm_linux_web_app.main` with `https_only = true` and `always_on = true` — relying party app is always available and TLS-enforced
- `azurerm_application_insights.main` wired to the Log Analytics workspace — provides request failure rate, availability, and dependency telemetry
- `azurerm_log_analytics_workspace.main` with configurable `log_retention_days` (default 30) provides durable telemetry

### ❌ Gaps
- `azurerm_service_plan.main` defaults to `B1` SKU — no autoscale or minimum instance count; single-instance B1 cannot survive a zone failure
- `azurerm_monitor_diagnostic_setting.main` references `azurerm_aadb2c_directory.main` which is not declared in this file — broken reference fails `terraform validate`

---

## Security

### ✅ Compliant
- `azurerm_key_vault.main` with `purge_protection_enabled = true`, `soft_delete_retention_days = 90`, `enable_rbac_authorization = true` — fully hardened key vault
- `azurerm_role_assignment.app_kv_secrets` grants the web app's system identity `Key Vault Secrets User` — least-privilege access
- `azurerm_role_assignment.deployer_kv_admin` grants deployer `Key Vault Administrator` via current client config — no hard-coded principal IDs
- `azurerm_linux_web_app.main` uses `SystemAssigned` identity — no stored credentials
- `https_only = true` enforces TLS on the relying party application
- `DataClassification = "Confidential"` applied to all resources

### ❌ Gaps
- `APPINSIGHTS_INSTRUMENTATIONKEY` stored in app settings as plaintext — should be sourced from Key Vault via `@Microsoft.KeyVault(...)` reference

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` SKU with variable retention

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `B1` App Service Plan runs continuously — add scale-to-zero or swap to `F1` for dev environments to reduce baseline cost
- B2C authentication charges ($0.00325/MAU for Premium P1) not addressed — the pattern provisions infrastructure but B2C MAU costs accumulate separately

---

## Operational Excellence

### ✅ Compliant
- Input validation on `project_name` (lowercase alphanumeric, max 14) and `environment` (allowed values)
- `random_string.suffix` prevents naming collisions
- Comprehensive outputs: `resource_group_name`, `web_app_url`, `web_app_name`, `key_vault_uri`, `app_insights_connection_string` (sensitive), `log_analytics_workspace_id`
- `azuread` provider included for B2C tenant operations
- `common_tags` uses `merge()` pattern supporting additional tags via `var.tags`

### ❌ Gaps
- None — operational excellence fully addressed in this pattern

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_application_insights.main` provides real-time performance metrics and failure analysis for the relying party app
- `azurerm_linux_web_app.main` uses Node 24 LTS — current LTS runtime
- Key Vault standard SKU supports adequate throughput for secret retrieval at B2C scale

### ❌ Gaps
- `B1` App Service SKU (1 vCore, 1.75 GB RAM) may be undersized for high-traffic B2C callback handling — no autoscale rule defined

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Broken B2C directory reference in diagnostic setting | Remove or replace `azurerm_monitor_diagnostic_setting.main` — B2C directory is not declared in this file | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | Plaintext App Insights key in app settings | Replace `instrumentation_key` with Key Vault reference: `@Microsoft.KeyVault(SecretUri=...)` | [ ] |
| Medium | B1 SKU with no autoscale | Upgrade to `P1v3` or add autoscale rules for production workloads | [ ] |
| Low | No private endpoint for Key Vault | Add `azurerm_private_endpoint` for `azurerm_key_vault.main` to prevent public access | [ ] |
| Low | Log retention 30 days | Increase to ≥90 days for identity audit trail compliance | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~71% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern is the most complete B2C implementation in the security patterns — it correctly combines the relying party web app, Key Vault, RBAC assignments, Application Insights, and Log Analytics.
- The `azuread` provider targets the home tenant by default; B2C-specific operations (registering apps, creating user flows) require the `azuread` provider to be re-configured with `tenant_id = <b2c-tenant-id>` — this is noted in the file comment but not enforced.
- `B2C_CLIENT_SECRET` is conspicuously absent from `app_settings` — the application likely requires a client secret to exchange the B2C authorization code; ensure this is stored as a Key Vault secret and referenced via app settings Key Vault reference.
