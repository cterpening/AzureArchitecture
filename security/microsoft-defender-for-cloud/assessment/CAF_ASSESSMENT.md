# CAF Assessment — Microsoft Defender for Cloud

**Last assessed:** 2026-10-02
**Pattern:** `security/microsoft-defender-for-cloud/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 11/24 total checks passed (~46%)

---

## Reliability

### ✅ Compliant
- `azurerm_log_analytics_workspace.this` deployed with `PerGB2018` SKU and `retention_in_days = 90` — adequate retention for security investigations
- `azurerm_security_center_contact.this` configured with `alert_notifications = true` and `alerts_to_admins = true` — alert escalation path defined

### ❌ Gaps
- `azurerm_user_assigned_identity.main` references `azurerm_resource_group.main` which is **not declared** (the file only declares `azurerm_resource_group.this`) — the `main` identity block is a broken cross-reference
- `azurerm_monitor_diagnostic_setting.main` references `azurerm_security_center_subscription_pricing.main` and `azurerm_log_analytics_workspace.main`, neither of which are declared in this file — the diagnostic setting is non-deployable as written
- No `azurerm_security_center_subscription_pricing` resource defined for any Defender plan (Servers, StorageAccounts, KeyVaults, etc.)

---

## Security

### ✅ Compliant
- `azurerm_security_center_workspace.this` connects the subscription to the provisioned Log Analytics workspace, centralising Defender data
- `azurerm_security_center_contact.this` registers a security contact with phone and email — incident response path exists
- `azurerm_user_assigned_identity.main` declared (though referencing a non-existent resource group — see Reliability)

### ❌ Gaps
- No `azurerm_security_center_subscription_pricing` resources — no Defender plans are actually enabled (Servers, AppServices, StorageAccounts, SqlServers, Containers, KeyVaults, Arm, Dns, OpenSourceRelationalDatabases)
- `azurerm_monitor_diagnostic_setting.main` target (`azurerm_security_center_subscription_pricing.main`) does not exist in this file — diagnostic telemetry for Defender itself will fail to deploy
- No `azurerm_security_center_auto_provisioning` resource — MMA/AMA agent auto-provisioning not enforced
- No private endpoint for the Log Analytics workspace — workspace ingestion traffic is over public internet

---

## Cost Optimization

### ✅ Compliant
- Log Analytics workspace uses `PerGB2018` pay-per-use billing — no committed-tier lock-in

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add a budget alert at ≥80% threshold (Defender plan costs can be significant and unpredictable)
- No Defender plan scoping — enabling all plans at subscription scope without usage review can generate unexpected costs; plan selection should be explicit
- No commitment-tier analysis for Log Analytics — at 90-day retention with Defender ingestion, a 100 GB/day commitment tier may be cheaper

---

## Operational Excellence

### ✅ Compliant
- Full tag set (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`) applied via `local.tags`
- `azurerm_security_center_contact.this` ensures alerts reach the right team
- `output "log_workspace_id"` exported — consumers can reference the workspace

### ❌ Gaps
- `azurerm_user_assigned_identity.main` references `azurerm_resource_group.main` instead of `azurerm_resource_group.this` — a copy-paste error that will cause a `terraform plan` failure
- `azurerm_monitor_diagnostic_setting.main` references two undeclared resources — will fail at plan time
- `required_version` not set in the `terraform {}` block — provider version pinned but Terraform CLI version is unconstrained

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_log_analytics_workspace.this` uses `PerGB2018` — ingestion throughput scales automatically
- `retention_in_days = 90` balances query freshness with storage cost for security data

### ❌ Gaps
- No `azurerm_security_center_subscription_pricing` — without enabled plans, no Defender telemetry is collected and workspace is underutilised
- No workspace data export or archival path for long-term retention beyond 90 days (regulatory requirements often mandate 1–7 years)

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | `azurerm_resource_group.main` undeclared | Change `azurerm_user_assigned_identity.main` to reference `azurerm_resource_group.this` | [ ] |
| High | `azurerm_monitor_diagnostic_setting.main` references non-existent resources | Remove or redirect to `azurerm_log_analytics_workspace.this` and a valid target resource | [ ] |
| High | No `azurerm_security_center_subscription_pricing` | Add plan resources for at minimum `Servers`, `StorageAccounts`, `KeyVaults`, and `Containers` | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No auto-provisioning | Add `azurerm_security_center_auto_provisioning "mma"` with `auto_provision = "On"` | [ ] |
| Medium | No private endpoint for Log Analytics | Add `azurerm_private_endpoint` for `oms` sub-resource | [ ] |
| Medium | `required_version` missing | Add `required_version = ">= 1.3.0"` to the `terraform {}` block | [ ] |
| Low | No long-term log archival | Configure Log Analytics workspace data export to a Storage Account for >90 day retention | [ ] |
| Low | No resource lock | Add `azurerm_management_lock` (`CanNotDelete`) on `azurerm_resource_group.this` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The file has two separate logical blocks that appear to have been merged from different templates: the `this`-suffixed resources (the real Defender pattern) and the `main`-suffixed resources (a boilerplate append that references non-existent locals and resources). The `main` block must be removed or reconciled before `terraform plan` will succeed.
- `azurerm_security_center_workspace` scope is hardcoded to `00000000-0000-0000-0000-000000000000` — this must be parameterised with `data.azurerm_subscription.current.id` before production use.
- `azurerm_security_center_contact.phone` is a placeholder value (`+1-555-000-0001`) — replace with a real on-call number.
- Defender for Servers Plan 2 enables MDE integration; ensure license compliance before enabling in production.
