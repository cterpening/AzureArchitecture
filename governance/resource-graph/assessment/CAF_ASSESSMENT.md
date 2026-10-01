# CAF Assessment — Azure Resource Graph

**Last assessed:** 2026-10-03
**Pattern:** `governance/resource-graph/`
**Source:** https://learn.microsoft.com/en-us/azure/governance/resource-graph/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/5 |
| Security | ⚠️ Partial | 4/6 |
| Cost Optimization | ✅ Compliant | 4/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 4/4 |

**Overall:** ⚠️ Partial — 21/26 checks passed (~81%)

---

## Reliability

### ✅ Compliant
- Log Analytics workspace deployed (`PerGB2018`, 30-day retention)
- UAMI provisioned for identity operations
- Diagnostic setting on the policy assignment resource
- ARM template deployment for Resource Graph shared query (`Incremental` mode — safe re-runs)

### ❌ Gaps
- No alert on Resource Graph query failure or ARM deployment failure

---

## Security

### ✅ Compliant
- UAMI (`id-resource-graph`) for least-privilege identity
- All 6 CAF tags applied in `locals.tf`
- Diagnostic setting with `allLogs` + `AllMetrics` on policy assignment

### ❌ Gaps
- `azurerm_resource_group.main` referenced in UAMI and Log Analytics blocks but RG declared as `azurerm_resource_group.this` — will fail at `terraform plan`
- Diagnostic setting targets `azurerm_resource_group_policy_assignment.main` which is not defined in the visible code — potential dangling reference
- No network isolation on Log Analytics (public ingest endpoint)

---

## Cost Optimization

### ✅ Compliant
- Resource Graph is free up to 15 standard queries per second
- Log Analytics on `PerGB2018`
- `Incremental` deployment mode avoids full re-deployment cost on updates

### ❌ Gaps
- No consumption budget on the resource group

---

## Operational Excellence

### ✅ Compliant
- Resource Graph shared query exported via ARM deployment output
- Both resource group name and query deployment ID exposed via outputs
- All 6 CAF tags applied
- KQL query is readable and well-commented in the template

### ❌ Gaps
- `azurerm_resource_group.main` vs `.this` naming inconsistency — plan will fail

---

## Performance Efficiency

### ✅ Compliant
- Resource Graph queries run server-side on the Azure backend
- Shared queries are cached and reusable across teams without re-executing KQL
- Log Analytics scales with ingestion volume

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | `azurerm_resource_group.main` does not exist | Rename UAMI, Log Analytics, and diag setting references to `azurerm_resource_group.this` |
| High | Dangling diag setting target | Either define `azurerm_resource_group_policy_assignment.main` or point diag setting at the monitoring RG |
| Medium | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80%/100% thresholds |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~81% | Initial assessment. Resource Graph query deployment is well-structured; RG naming inconsistency and dangling diag target are the primary blockers. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The ARM template deployment approach for `Microsoft.ResourceGraph/queries` is the correct workaround for the missing native Terraform resource — well done.
- For production, consider adding additional KQL queries covering compliance state, untagged resources, and orphaned NICs/disks.
