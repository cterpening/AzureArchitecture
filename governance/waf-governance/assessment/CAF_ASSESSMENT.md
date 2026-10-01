# CAF Assessment — WAF Governance

**Last assessed:** 2026-10-03
**Pattern:** `governance/waf-governance/`
**Source:** https://learn.microsoft.com/en-us/azure/well-architected/
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ✅ Compliant | 5/6 |
| Cost Optimization | ✅ Compliant | 4/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/4 |

**Overall:** ⚠️ Partial — 20/26 checks passed (~77%)

---

## Reliability

### ✅ Compliant
- Log Analytics workspace deployed (`PerGB2018`, 90-day retention — higher than minimum)
- Monitor action group (`ag-waf-<env>`) for WAF alerting
- Diagnostic setting on Log Analytics workspace itself with `AllMetrics`

### ❌ Gaps
- Policy assignment uses `count = 0` — never deployed; tag enforcement is effectively disabled
- No activity log alert on WAF policy changes or management group assignment changes

---

## Security

### ✅ Compliant
- All 6 CAF tags applied in locals block
- `DataClassification` variable-driven
- Management group policy assignment for CAF tag enforcement (when `count > 0`)
- System-assigned identity on the policy assignment for RBAC-based remediation
- Log Analytics workspace with 90-day retention for extended audit trail

### ❌ Gaps
- `count = 0` on policy assignment means tag enforcement is never active in a default deployment

---

## Cost Optimization

### ✅ Compliant
- Log Analytics on `PerGB2018`
- Azure Policy is free
- Action group has no ongoing cost
- 90-day retention is explicitly budgeted (3× default)

### ❌ Gaps
- No consumption budget on the resource group

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied consistently
- Action group ready for alerting wiring
- Diagnostic setting on the workspace for observability into Log Analytics itself
- `count = 0` is clearly commented as a feature flag — communicates intent

### ❌ Gaps
- Policy assignment gated behind `count = 0` — deployment is incomplete without manual count override

---

## Performance Efficiency

### ✅ Compliant
- Policy evaluation is server-side
- Log Analytics scales with ingestion volume

### ❌ Gaps
- No WAF-specific metric alerts wired to the action group
- No Azure Advisor integration for WAF recommendations

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Policy assignment never deploys (`count = 0`) | Change to `count = 1` or use a `var.enable_policy_assignment` boolean variable |
| Medium | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80%/100% thresholds |
| Medium | No metric alerts | Wire `azurerm_monitor_metric_alert` resources to the existing action group |
| Low | No Advisor integration | Add `azurerm_monitor_activity_log_alert` on Advisor recommendations category |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~77% | Initial assessment. Good Log Analytics + action group structure; policy enforcement disabled by default is the primary operational gap. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `count = 0` on the policy assignment is intentional scaffolding, but should be converted to a `var.enable_policy_enforcement` boolean with `count = var.enable_policy_enforcement ? 1 : 0` for clarity.
- This pattern is a good starting point for a WAF governance workbook — consider adding `azurerm_monitor_workbook` resources to visualise WAF pillar scores.
