# CAF Assessment — Privileged Identity Management (PIM)

**Last assessed:** 2026-10-02
**Pattern:** `security/pim/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 4/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 14/24 total checks passed (~58%)

---

## Reliability

### ✅ Compliant
- `azurerm_log_analytics_workspace.this` with `retention_in_days = 365` — full-year audit log retention, appropriate for PIM compliance requirements
- `azurerm_storage_account.audit` uses `account_replication_type = "GRS"` — geo-redundant replication for audit log archival
- `azurerm_storage_account.audit` has `min_tls_version = "TLS1_2"` — transport security enforced

### ❌ Gaps
- No `azurerm_management_lock` on the resource group or storage account — audit logs could be inadvertently deleted
- `azurerm_resource_group_template_deployment.pim_policy` deploys an empty ARM template with no resources — a placeholder stub, not a real PIM role management policy deployment

---

## Security

### ✅ Compliant
- `azurerm_key_vault.this` has `purge_protection_enabled = true`, `soft_delete_retention_days = 90`, and `public_network_access_enabled = false` — strong Key Vault hardening
- `azurerm_monitor_diagnostic_setting.kv` captures `AuditEvent` category to Log Analytics — all key access is audited
- `azurerm_storage_account.audit` has `allow_nested_items_to_be_public = false` — no anonymous blob access
- `azurerm_user_assigned_identity.breakglass` provides a managed identity for break-glass automation — no service principal secret required

### ❌ Gaps
- `azurerm_key_vault.this` has no `network_acls` block — while `public_network_access_enabled = false` blocks public traffic, there is no private endpoint defined to allow private connectivity
- No customer-managed key (CMK) for `azurerm_storage_account.audit` — audit log data at rest is encrypted with Microsoft-managed keys only
- No `azurerm_key_vault_access_policy` or RBAC role assignments on the Key Vault — no principal has explicit access, including the break-glass identity

---

## Cost Optimization

### ✅ Compliant
- `azurerm_storage_account.audit` uses `Standard` tier with `GRS` — cost-effective for write-once audit archival

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add a budget alert at ≥80% threshold
- Log Analytics `retention_in_days = 365` at `PerGB2018` pricing is expensive at scale; consider Interactive Retention + Archive tiering for months 31–365
- No lifecycle management policy on the audit storage account — old blobs are retained indefinitely at full hot-tier pricing

---

## Operational Excellence

### ✅ Compliant
- Comprehensive tag set including `DataClassification = "Internal"` applied consistently across all resources
- All four outputs defined: `resource_group_name`, `log_analytics_workspace_id`, `audit_storage_name`, `breakglass_identity_client_id`
- `azurerm_monitor_diagnostic_setting.storage` captures `StorageWrite` events for the audit blob service — tamper evidence trail
- `azurerm_monitor_diagnostic_setting.kv` captures Key Vault `AuditEvent` — operational visibility into secret access

### ❌ Gaps
- `azurerm_resource_group_template_deployment.pim_policy` is an empty ARM template stub (`resources = []`) — PIM role activation settings (max activation duration, MFA requirement, approval workflows) are documented as out-of-scope but no link or runbook is provided in the template output beyond a string comment

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_log_analytics_workspace.this` uses `PerGB2018` — scales with ingestion volume
- `azurerm_storage_account.audit` uses `StorageV2` — current-generation, high-throughput storage

### ❌ Gaps
- No storage account lifecycle policy — as audit logs accumulate over 365+ days, hot-tier costs grow linearly; move objects older than 90 days to Cool and 365 days to Archive
- No diagnostic setting on the `azurerm_user_assigned_identity.breakglass` resource itself — identity-level audit metrics are not captured

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No private endpoint for Key Vault | Add `azurerm_private_endpoint` targeting `vault` sub-resource of `azurerm_key_vault.this` | [ ] |
| High | No Key Vault access policy / RBAC | Add `azurerm_role_assignment` granting `Key Vault Secrets User` to `azurerm_user_assigned_identity.breakglass` | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | ARM template stub is empty | Replace `azurerm_resource_group_template_deployment.pim_policy` with actual PIM role setting definitions, or document a `null_resource` + CLI approach with a real script | [ ] |
| Medium | No resource lock on audit storage | Add `azurerm_management_lock` (`CanNotDelete`) to `azurerm_storage_account.audit` | [ ] |
| Medium | No CMK for storage | Add `azurerm_storage_account_customer_managed_key` referencing a key in `azurerm_key_vault.this` | [ ] |
| Medium | No storage lifecycle policy | Add `azurerm_storage_management_policy` to tier blobs: Cool at 90 days, Archive at 365 days | [ ] |
| Low | No diagnostic setting on break-glass identity | Add `azurerm_monitor_diagnostic_setting` targeting `azurerm_user_assigned_identity.breakglass` | [ ] |
| Low | Log Analytics archive tiering | Enable Interactive Retention + Archive for days 31–365 to reduce per-GB cost | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- PIM role activation policies (max duration, MFA on activate, approval requirements, notification settings) cannot be directly managed via `azurerm` provider 3.x. They require either the `azuread` provider's `azuread_privileged_access_group_eligibility_schedule` / `azuread_group_role_management_policy` resources, direct ARM/REST calls, or the Microsoft Graph API. The ARM stub in this pattern correctly acknowledges this limitation but offers no actionable alternative.
- The break-glass identity (`uid-pim-breakglass-*`) should be assigned to a restricted Azure AD group and its activation should trigger an alert. Consider integrating with `azurerm_monitor_action_group` and `azurerm_monitor_activity_log_alert` targeting the break-glass principal ID.
- `retention_in_days = 365` on Log Analytics will satisfy most regulatory PIM audit requirements (ISO 27001, SOC 2 Type II) without additional archival, but HIPAA BAAs and FedRAMP may require longer periods — use the storage account archival path in that case.
