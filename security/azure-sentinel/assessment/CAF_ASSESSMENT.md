# CAF Assessment — Azure Sentinel (Basic)

**Last assessed:** 2026-10-02
**Pattern:** `security/azure-sentinel/`
**Source:** https://learn.microsoft.com/en-us/azure/sentinel/overview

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
- `azurerm_sentinel_log_analytics_workspace_onboarding.this` correctly onboards Sentinel to `azurerm_log_analytics_workspace.this`
- `azurerm_log_analytics_workspace.this` uses 90-day retention — appropriate for security event analysis

### ❌ Gaps
- No analytics rules, watchlists, or automation rules defined — Sentinel is onboarded but produces no detections
- No data connectors configured (`azurerm_sentinel_data_connector_*`) — no data is flowing into the workspace
- Broken references: `azurerm_monitor_diagnostic_setting.main` references `azurerm_resource_group.main` and `.main` Log Analytics workspace, but the declared resources use `.this` — file fails `terraform validate`

---

## Security

### ✅ Compliant
- `azurerm_user_assigned_identity.main` defined
- `azurerm_monitor_diagnostic_setting.main` configured with `allLogs` and `AllMetrics`
- `DataClassification = "Confidential"` tag applied

### ❌ Gaps
- No RBAC role assignments for Sentinel roles (`Microsoft Sentinel Reader`, `Contributor`, `Responder`) — workspace access is uncontrolled
- No `azurerm_key_vault` — Sentinel automation playbooks and Logic App connectors require secrets management
- No customer-managed key (CMK) encryption for the Log Analytics workspace — required for high-sensitivity environments

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` pay-per-GB ingestion model

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- No Sentinel commitment tier configured — for workspaces ingesting >100 GB/day, commitment tiers provide significant savings over PerGB2018
- No data collection rules or ingestion filters to control what data flows into Sentinel (all ingested data is billable)

---

## Operational Excellence

### ✅ Compliant
- Consistent tag schema applied to all resources
- `azurerm_sentinel_log_analytics_workspace_onboarding.this` wires Sentinel to the workspace
- Terraform provider pinned to `~> 3.0`

### ❌ Gaps
- Broken resource references (`.main` vs `.this`) prevent `terraform validate` from passing
- No outputs defined — Sentinel workspace ID, workspace name, and onboarding status should be exported for downstream stack references

---

## Performance Efficiency

### ✅ Compliant
- `PerGB2018` Log Analytics SKU scales automatically with ingestion volume

### ❌ Gaps
- No commitment tier or capacity reservation configured — affects query performance at scale for high-volume ingestion
- No `azurerm_sentinel_alert_rule_scheduled` defined — without analytics rules, Sentinel generates no signal and provides no detection value

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Broken `.main` vs `.this` references | Align all resource names to use `.this` convention; fix diagnostic setting target | [ ] |
| High | No data connectors | Add `azurerm_sentinel_data_connector_azure_active_directory` and other relevant connectors | [ ] |
| High | No analytics rules | Add at minimum one `azurerm_sentinel_alert_rule_scheduled` or `_ms_security_incident` rule | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No RBAC assignments | Add `azurerm_role_assignment` for `Microsoft Sentinel Reader/Contributor/Responder` roles | [ ] |
| Medium | No Key Vault | Add `azurerm_key_vault` for playbook secrets and automation credentials | [ ] |
| Low | No outputs | Export workspace ID and name as Terraform outputs | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the minimal `azure-sentinel` pattern. See `security/azure-sentinel-siem/` for a more complete implementation with analytics rules, watchlists, and automation.
- `azurerm_sentinel_log_analytics_workspace_onboarding` cannot be destroyed without first disabling Sentinel on the workspace; plan destruction carefully.
- Sentinel costs include both the Log Analytics ingestion cost and a Sentinel per-GB charge; budget accordingly.
