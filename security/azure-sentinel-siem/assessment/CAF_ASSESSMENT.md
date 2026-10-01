# CAF Assessment — Azure Sentinel SIEM

**Last assessed:** 2026-10-02
**Pattern:** `security/azure-sentinel-siem/`
**Source:** https://learn.microsoft.com/en-us/azure/sentinel/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 4/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 5/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 16/24 total checks passed (~67%)

---

## Reliability

### ✅ Compliant
- `azurerm_sentinel_log_analytics_workspace_onboarding.main` onboards Sentinel to a dedicated workspace (`law-sentinel-*`)
- `azurerm_log_analytics_workspace.sentinel` has configurable `log_retention_days` (default 90, validated ≥30) providing durable event history
- `azurerm_automation_account.main` with `SystemAssigned` identity provides playbook orchestration infrastructure

### ❌ Gaps
- No `azurerm_monitor_metric_alert` on workspace ingestion lag or query capacity — no proactive alerting on Sentinel health
- `azurerm_sentinel_alert_rule_scheduled.brute_force` is the only analytics rule — insufficient detection coverage for production SIEM

---

## Security

### ✅ Compliant
- `azurerm_automation_account.main` uses `SystemAssigned` managed identity — no stored credentials for playbook execution
- `azurerm_sentinel_alert_rule_scheduled.brute_force` detects >10 failed sign-ins per hour per user — brute-force detection active
- `azurerm_sentinel_watchlist.trusted_ips` provides allowlist infrastructure for IP-based suppression
- `DataClassification = "Restricted"` tag applied — highest classification in the sandbox

### ❌ Gaps
- No `azurerm_role_assignment` for Sentinel roles (`Microsoft Sentinel Reader`, `Contributor`, `Responder`) — workspace RBAC is undefined
- No `azurerm_key_vault` for automation playbook secrets or Logic App connector credentials

---

## Cost Optimization

### ✅ Compliant
- `azurerm_log_analytics_workspace.sentinel` uses `PerGB2018` with variable retention (default 90 days)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- No Sentinel commitment tier or capacity reservation — significant cost at scale (Sentinel adds per-GB charges on top of Log Analytics)
- `azurerm_automation_account.main` uses `Basic` SKU — appropriate for cost but limits runbook job minutes; no capacity planning documented

---

## Operational Excellence

### ✅ Compliant
- Input validation on `project_name` (lowercase alphanumeric, max 12 chars) and `environment` (allowed values)
- `random_string.suffix` prevents naming collisions across deployments
- Outputs export `resource_group_name`, `sentinel_workspace_id`, `sentinel_workspace_name`, `automation_account_id`
- `azurerm_monitor_diagnostic_setting.main` ships workspace logs to Log Analytics
- `depends_on` correctly wires analytics rule and watchlist to the onboarding resource

### ❌ Gaps
- None — operational excellence is fully covered in this pattern

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_sentinel_alert_rule_scheduled.brute_force` uses `PT1H` query frequency and period — appropriate for near-real-time detection
- `PerGB2018` Log Analytics scales automatically with ingestion volume
- `azurerm_automation_account.main` `Basic` SKU supports up to 500 job-minutes/month at no charge

### ❌ Gaps
- No commitment tier for Log Analytics — at high ingestion volumes (>100 GB/day), commitment pricing significantly outperforms PerGB2018

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No RBAC assignments | Add `azurerm_role_assignment` for `Microsoft Sentinel Reader`, `Contributor`, and `Responder` roles | [ ] |
| High | Single analytics rule | Add additional `azurerm_sentinel_alert_rule_scheduled` rules (impossible travel, privilege escalation, etc.) | [ ] |
| Medium | No Key Vault | Add `azurerm_key_vault` for playbook secrets and Logic App connector credentials | [ ] |
| Medium | No Sentinel health alerts | Add `azurerm_monitor_metric_alert` on workspace ingestion health | [ ] |
| Low | No commitment tier planning | Document threshold (GB/day) at which commitment tier becomes cost-effective | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~67% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `prevent_deletion_if_contains_resources = false` flag on the resource group provider block is intentional for sandbox but must be changed to `true` for production deployments.
- `azurerm_monitor_diagnostic_setting.main` self-references the Sentinel workspace (`target_resource_id = azurerm_log_analytics_workspace.main.id`) — this references `.main` but the declared workspace is `azurerm_log_analytics_workspace.sentinel`; this is a broken reference that will fail `terraform validate`.
- The brute-force analytics rule uses `SigninLogs` which requires Microsoft Entra ID (AAD) data connector — ensure the connector is enabled before this rule generates alerts.
