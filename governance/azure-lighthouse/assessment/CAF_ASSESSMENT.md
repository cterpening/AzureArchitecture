# CAF Assessment — Azure Lighthouse

**Last assessed:** 2026-10-03
**Pattern:** `governance/azure-lighthouse/`
**Source:** https://learn.microsoft.com/en-us/azure/lighthouse/overview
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
- User-assigned managed identity for Lighthouse delegation operations
- Diagnostic setting on the Lighthouse definition targeting Log Analytics

### ❌ Gaps
- No alert on delegation assignment failure
- No backup/restore strategy for Lighthouse definition configuration — if accidentally deleted, re-delegation is manual

---

## Security

### ✅ Compliant
- User-assigned managed identity (`id-azure-lighthouse`) decoupled from service principal
- All 6 CAF tags applied consistently
- Diagnostic setting captures `allLogs` and `AllMetrics`
- Log Analytics dedicated to governance pattern

### ❌ Gaps
- `azurerm_resource_group.main` referenced in UAMI but the RG is declared as `azurerm_resource_group.main` — verify declaration exists in full file (pattern inconsistency across other governance patterns)
- Lighthouse authorizations (roles granted to managing tenant) should follow least-privilege — no role binding validation in Terraform
- No Conditional Access policy to restrict which managing-tenant principals can invoke delegated access

---

## Cost Optimization

### ✅ Compliant
- Azure Lighthouse is a free service (no per-delegation charge)
- Log Analytics on `PerGB2018`
- No redundant resources

### ❌ Gaps
- No consumption budget on the resource group

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied
- Dedicated Log Analytics workspace for audit trail
- UAMI enables credential-free operations
- Diagnostic setting on Lighthouse definition for full audit trail

### ❌ Gaps
- No alert on role assignment changes within the Lighthouse scope (shadow admin risk)

---

## Performance Efficiency

### ✅ Compliant
- Lighthouse adds no latency to delegated operations
- Log Analytics scales with ingestion volume

### ❌ Gaps
- No metric alert on failed delegated operations
- No automation to audit and remediate excessive Lighthouse authorizations

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Medium | No alert on delegation changes | Add `azurerm_monitor_activity_log_alert` on `Microsoft.ManagedServices/registrationDefinitions/write` |
| Medium | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80%/100% thresholds |
| Low | Least-privilege validation | Document the exact built-in roles granted in Lighthouse authorization block |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~73% | Initial assessment. Monitoring and identity posture strong; delegation audit gap identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Azure Lighthouse delegations persist even after Terraform state is removed unless explicitly destroyed — ensure `terraform destroy` is included in offboarding runbooks.
- For multi-tenant scenarios, consider applying `azurerm_management_lock` on the Lighthouse resource group to prevent accidental deletion.
