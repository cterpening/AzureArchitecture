# CAF Assessment — Defender for Cloud

**Last assessed:** 2026-10-02
**Pattern:** `security/defender-for-cloud/`
**Source:** https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-cloud-introduction

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ✅ Compliant | 5/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 17/24 total checks passed (~71%)

---

## Reliability

### ✅ Compliant
- Six `azurerm_security_center_subscription_pricing` resources enable Defender for `VirtualMachines`, `SqlServers`, `StorageAccounts`, `Containers`, `KeyVaults`, and `Arm` — broad threat coverage
- `azurerm_security_center_workspace.sc_workspace` associates the subscription-scoped Defender with the dedicated `law-dfc-*` Log Analytics workspace for centralised telemetry
- `azurerm_log_analytics_workspace.law` provisioned with 90-day retention for security event durability

### ❌ Gaps
- No `azurerm_monitor_metric_alert` on Defender security score degradation — no alerting when security posture drops
- No `azurerm_security_center_auto_provisioning` resource to ensure the Log Analytics agent is auto-provisioned on new VMs added to the subscription

---

## Security

### ✅ Compliant
- `azurerm_subscription_policy_assignment.asb` assigns the Azure Security Benchmark initiative (`1f3afdf9-d0c9-4c3d-847f-89da613e70a8`) at subscription scope — enforces security baseline
- `azurerm_subscription_policy_assignment.require_tags` enforces `Environment` tag on resource groups — governance gate
- `azurerm_security_center_contact.contact` configured with `alert_notifications = true` and `alerts_to_admins = true` — security alerts routed to humans
- Both policy assignments use `SystemAssigned` identity for remediation tasks
- `azurerm_security_center_workspace.sc_workspace` scoped to subscription — full-subscription coverage
- `DataClassification = "Internal"` tag on all resources

### ❌ Gaps
- `azurerm_monitor_diagnostic_setting.main` references `azurerm_security_center_subscription_pricing.main` which doesn't exist (the resources are named `defender_vms`, `defender_sql`, etc.) — file fails `terraform validate`

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` SKU at 90-day retention

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- Six Defender plan activations carry subscription-level costs; no cost annotation or conditional enabling per environment
- No `azurerm_security_center_subscription_pricing` for `AppServices`, `Dns`, or `OpenSourceRelationalDatabases` — gaps in coverage may trigger Defender recommendations that increase perceived security debt without budget allocation

---

## Operational Excellence

### ✅ Compliant
- Outputs export `resource_group_name`, `log_analytics_workspace_id`, `security_center_workspace_id`
- `data.azurerm_client_config.current` used for dynamic subscription ID — no hard-coded IDs
- `azurerm_subscription_policy_assignment` resources use descriptive `display_name` values
- Terraform version pinned to `>= 1.3.0`

### ❌ Gaps
- Broken reference in `azurerm_monitor_diagnostic_setting.main` (targets non-existent `.main` pricing resource) prevents `terraform validate` from passing

---

## Performance Efficiency

### ✅ Compliant
- Defender for Cloud is a managed platform service — no sizing or scaling configuration required
- Log Analytics `PerGB2018` scales with ingestion volume
- Subscription-scoped policy assignments apply centrally without per-resource overhead
- 90-day Log Analytics retention provides adequate query history for security investigations

### ❌ Gaps
- None

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Broken diagnostic setting reference | Remove or fix `azurerm_monitor_diagnostic_setting.main` — target a valid resource (e.g., the Log Analytics workspace itself) | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No auto-provisioning setting | Add `azurerm_security_center_auto_provisioning` with `auto_provision = "On"` for MMA/AMA | [ ] |
| Medium | No security score alert | Add `azurerm_monitor_metric_alert` on Defender security score metric | [ ] |
| Low | Missing Defender plan coverage | Consider adding `AppServices` and `Dns` Defender plans if in scope | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~71% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- `azurerm_security_center_subscription_pricing` resources are subscription-scoped and will affect all resources in the subscription, not just those in this resource group — confirm subscription-level enablement is intentional.
- The Azure Security Benchmark policy initiative ID (`1f3afdf9-d0c9-4c3d-847f-89da613e70a8`) is the correct built-in initiative ID as of 2024; verify this ID hasn't been superseded by Microsoft Defender for Cloud Benchmark v2 or v3.
- `azurerm_security_center_contact` resource supports only one contact per subscription; ensure this is the intended security alias.
