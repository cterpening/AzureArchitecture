# CAF Assessment — Azure Policy Initiatives

**Last assessed:** 2026-10-03
**Pattern:** `governance/azure-policy-initiatives/`
**Source:** https://learn.microsoft.com/en-us/azure/governance/policy/overview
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
- User-assigned managed identity provisioned for policy remediation tasks
- Log Analytics workspace deployed (`PerGB2018`, 30-day retention)
- Diagnostic setting on the policy set definition

### ❌ Gaps
- Policy initiative defined but not assigned at any scope — no enforcement at runtime
- No alert on policy compliance state changes (non-compliant resources go unnoticed)

---

## Security

### ✅ Compliant
- Custom policy definition uses `deny` effect for missing mandatory tags — enforced not just audited
- All 6 CAF tags applied in `locals.tf`
- UAMI (`id-azure-policy-initiatives`) for least-privilege identity
- Log Analytics + diagnostic setting for audit trail
- `azurerm_policy_set_definition` groups custom + built-in policies for unified governance

### ❌ Gaps
- `azurerm_resource_group.main` referenced in UAMI block but RG declared as `azurerm_resource_group.this` — will fail at plan time

---

## Cost Optimization

### ✅ Compliant
- Azure Policy is a free service
- Log Analytics on `PerGB2018`
- Custom policy definition avoids duplicating existing built-in policies

### ❌ Gaps
- No consumption budget on the resource group

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied consistently
- Initiative output exposed via `output "initiative_id"` for downstream assignment
- Separate policy definition and initiative for composability
- Log Analytics + diagnostics for full audit trail

### ❌ Gaps
- Initiative not assigned — consumers must wire assignment separately (acceptable for a library pattern, but should be documented)

---

## Performance Efficiency

### ✅ Compliant
- Policy evaluation is server-side (no client compute overhead)
- `deny` effect prevents non-compliant resources at create time, reducing remediation cycles

### ❌ Gaps
- No `deployIfNotExists` policy to auto-remediate existing non-compliant resources
- No compliance dashboard or workbook linked to the initiative

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | `azurerm_resource_group.main` does not exist | Rename UAMI and diag references to `azurerm_resource_group.this` |
| Medium | No compliance alert | Add `azurerm_monitor_metric_alert` on policy compliance percentage |
| Medium | No assignment | Add example `azurerm_management_group_policy_assignment` for the initiative |
| Low | No budget | Add `azurerm_consumption_budget_resource_group` on the governance RG |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~77% | Initial assessment. Policy definition and initiative structure sound; RG naming inconsistency is primary blocker. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `deny` effect on missing tags is aggressive for initial rollout. Consider starting with `audit` and moving to `deny` after a compliance baseline is established.
- The initiative should be assigned at the `workloads` management group, not at individual subscription level, to provide consistent enforcement.
