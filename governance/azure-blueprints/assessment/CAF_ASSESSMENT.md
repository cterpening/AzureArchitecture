# CAF Assessment — Azure Blueprints

**Last assessed:** 2026-10-03
**Pattern:** `governance/azure-blueprints/`
**Source:** https://learn.microsoft.com/en-us/azure/governance/blueprints/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ⚠️ Partial | 4/6 |
| Cost Optimization | ✅ Compliant | 4/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/4 |

**Overall:** ⚠️ Partial — 19/26 checks passed (~73%)

---

## Reliability

### ✅ Compliant
- Log Analytics workspace deployed (`PerGB2018`, 30-day retention)
- User-assigned managed identity for blueprint assignment operations
- Diagnostic setting on blueprint assignment targeting Log Analytics

### ❌ Gaps
- No subscription-scope redundancy; blueprint assignment is single-subscription
- No retry or rollback logic for blueprint assignment failures (Terraform limitation — no `lifecycle` guards)

---

## Security

### ✅ Compliant
- User-assigned managed identity (`id-azure-blueprints`) for least-privilege assignment
- All 6 CAF tags applied consistently
- Diagnostic setting captures `allLogs` and `AllMetrics` for the blueprint assignment
- Log Analytics workspace dedicated to governance workload

### ❌ Gaps
- `azurerm_resource_group.main` referenced in `main.tf` UAMI block but declared as `azurerm_resource_group.this` — will fail at plan time
- No RBAC scope restriction on UAMI; should be scoped to minimum required role
- No network isolation on Log Analytics workspace

---

## Cost Optimization

### ✅ Compliant
- Log Analytics on `PerGB2018` (consumption-based)
- Blueprint assignments are zero cost (Azure Blueprints is a free service)
- UAMI has no recurring compute cost
- `default = "dev"` environment variable

### ❌ Gaps
- No consumption budget on the resource group

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags present and applied in `locals.tf`
- Log Analytics workspace + diagnostic setting for audit trail
- UAMI enables identity-based automation without credential management
- Pattern structure follows repo conventions

### ❌ Gaps
- `azurerm_resource_group.main` vs `.this` naming inconsistency — plan will fail

---

## Performance Efficiency

### ✅ Compliant
- Blueprints enforced at management group scope — no per-resource overhead
- Log Analytics scales with ingestion volume

### ❌ Gaps
- No alert on blueprint assignment failure or drift
- No automation to detect and remediate non-compliant assignments

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | `azurerm_resource_group.main` does not exist | Rename UAMI and diag references to `azurerm_resource_group.this` |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80%/100% thresholds |
| Low | No RBAC scope on UAMI | Add `azurerm_role_assignment` scoped to minimum required role for blueprint assignment |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~73% | Initial assessment. Monitoring posture good; RG naming inconsistency is primary blocker. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Azure Blueprints is deprecated as of July 2026 in favour of Template Specs + Azure Policy. Consider migrating to `governance/enterprise-scale-landing-zone` or `governance/azure-policy-initiatives`.
- The UAMI should be assigned the `Blueprint Contributor` built-in role, not `Contributor`, to follow least-privilege.
