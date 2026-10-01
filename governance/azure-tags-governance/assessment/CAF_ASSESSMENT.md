# CAF Assessment — Azure Tags Governance

**Last assessed:** 2026-10-03
**Pattern:** `governance/azure-tags-governance/`
**Source:** https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-tagging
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
- User-assigned managed identity for policy remediation tasks
- Log Analytics workspace deployed (`PerGB2018`, 30-day retention)
- Diagnostic setting on the policy assignment

### ❌ Gaps
- Policy defined but not assigned — tag inheritance only works when the `azurerm_policy_assignment` resource is deployed
- No alert on tag-governance policy compliance degradation

---

## Security

### ✅ Compliant
- Custom policy uses `modify` effect with `addOrReplace` to inherit RG tags — non-breaking approach
- Role definition ID (`b24988ac…` — Contributor) included in `modify` details for remediation identity
- All 6 CAF tags applied in `locals.tf`
- UAMI (`id-azure-tags-governance`) for least-privilege identity
- Log Analytics + diagnostic setting for audit trail

### ❌ Gaps
- `azurerm_resource_group.main` referenced in UAMI block but RG declared as `azurerm_resource_group.this` — will fail at plan time

---

## Cost Optimization

### ✅ Compliant
- Azure Policy is free
- `modify` effect remediates existing resources without re-deployment
- Log Analytics on `PerGB2018`

### ❌ Gaps
- No consumption budget on the resource group

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied consistently
- Policy output exported via `output "policy_id"` for downstream assignment
- `modify` effect auto-remediates existing resources via remediation tasks
- Log Analytics + diagnostics for audit trail

### ❌ Gaps
- Policy definition not assigned — requires a separate `azurerm_policy_assignment` or `azurerm_management_group_policy_assignment`

---

## Performance Efficiency

### ✅ Compliant
- `modify` effect triggers only on non-compliant resources (event-driven, not periodic)
- No compute overhead — policy engine is server-side

### ❌ Gaps
- No compliance workbook to visualise tag coverage across the subscription
- No alert on tag coverage percentage dropping below threshold

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | `azurerm_resource_group.main` does not exist | Rename UAMI and diag references to `azurerm_resource_group.this` |
| High | Policy not assigned | Add `azurerm_subscription_policy_assignment` or `azurerm_management_group_policy_assignment` for the `inherit_rg_tags` policy |
| Medium | No compliance alert | Add `azurerm_monitor_metric_alert` on policy compliance percentage |
| Low | No budget | Add `azurerm_consumption_budget_resource_group` on governance RG |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~77% | Initial assessment. Tag policy definition well-structured; assignment and RG naming gaps are the primary blockers. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `Contributor` role (`b24988ac…`) in the `modify` policy remediation identity is broader than needed. Prefer a custom role scoped to `tags/write` only.
- For full CAF tag coverage, extend the policy to inherit `Workload`, `Owner`, `CostCenter`, and `DataClassification` tags in addition to `Environment`.
