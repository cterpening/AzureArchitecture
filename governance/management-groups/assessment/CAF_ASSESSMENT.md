# CAF Assessment — Management Groups

**Last assessed:** 2026-10-03
**Pattern:** `governance/management-groups/`
**Source:** https://learn.microsoft.com/en-us/azure/governance/management-groups/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/5 |
| Security | ✅ Compliant | 6/6 |
| Cost Optimization | ⚠️ Partial | 4/5 |
| Operational Excellence | ✅ Compliant | 6/6 |
| Performance Efficiency | ✅ Compliant | 4/4 |

**Overall:** ✅ Compliant — 25/26 checks passed (~96%)

---

## Reliability

### ✅ Compliant
- Four management groups deployed: Platform, Workloads, Sandbox, Decommissioned — full CAF enterprise hierarchy
- Dedicated monitoring resource group (`rg-mgmt-groups-<env>`) separate from tenant-scoped MG resources
- UAMI provisioned for identity operations
- Log Analytics workspace (`PerGB2018`, 30-day retention)
- Diagnostic setting on monitoring RG with `allLogs`

---

## Security

### ✅ Compliant
- All 6 CAF tags present in `variables.tf` locals block (all variables, not hardcoded)
- `DataClassification` variable-driven (not hardcoded to a single value)
- UAMI (`id-mgmt-groups`) for least-privilege identity
- `data.azurerm_subscription.current` for tenant-aware resource placement
- `root_management_group_id` variable prevents tenant root group as deployment root
- Log Analytics + diagnostic setting for governance audit trail

---

## Cost Optimization

### ✅ Compliant
- Management groups are a free Azure service
- Log Analytics on `PerGB2018`
- Monitoring resource group is minimal (UAMI + Log Analytics only)

### ❌ Gaps
- No consumption budget on the monitoring resource group

---

## Operational Excellence

### ✅ Compliant
- All 4 management group IDs exported via outputs for downstream use
- Log Analytics dedicated to management group governance
- All 6 CAF tags consistently applied
- Pattern cleanly separates tenant-scoped MG resources from subscription-scoped monitoring
- `locals.tf` uses consistent naming convention (`mg-<workload>-<tier>`)

---

## Performance Efficiency

### ✅ Compliant
- Management group hierarchy evaluation is server-side
- No compute resources deployed — zero ongoing performance overhead

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Low | No consumption budget | Add `azurerm_consumption_budget_resource_group` on the monitoring RG with 80%/100% thresholds |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~96% | Initial assessment. Clean full-hierarchy MG pattern with monitoring separation. Only gap is missing budget alert. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern correctly separates tenant-scoped resources (management groups) from subscription-scoped resources (monitoring RG) — a common source of Terraform plan failures in other governance patterns.
- The `Decommissioned` management group is a CAF best practice for graceful workload retirement.
- Set `root_management_group_id` to your actual tenant root group ID before deploying — the default `mg-root` is a placeholder.
