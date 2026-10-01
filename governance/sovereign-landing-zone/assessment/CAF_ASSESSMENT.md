# CAF Assessment — Sovereign Landing Zone

**Last assessed:** 2026-10-03
**Pattern:** `governance/sovereign-landing-zone/`
**Source:** https://learn.microsoft.com/en-us/industry/sovereignty/slz-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/5 |
| Security | ✅ Compliant | 6/6 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/4 |

**Overall:** ⚠️ Partial — 22/26 checks passed (~85%)

---

## Reliability

### ✅ Compliant
- Log Analytics workspace with 365-day retention (sovereign/compliance-grade)
- Diagnostic setting on management group with `allLogs` + `AllMetrics`
- Azure Key Vault Premium with purge protection enabled + 90-day soft-delete retention
- `usgovvirginia` default region — correctly targets Azure Government regions for sovereign deployments
- Policy assignment for allowed locations restricts resources to approved sovereign regions

---

## Security

### ✅ Compliant
- Key Vault Premium SKU with `purge_protection_enabled = true` and `soft_delete_retention_days = 90`
- Key Vault enabled for disk encryption (`enabled_for_disk_encryption = true`)
- `DataClassification = "Confidential"` default — highest sensitivity classification
- Subscription policy assignment (`allowed_locations`) restricts workloads to sovereign regions only
- All 6 CAF tags applied in locals block
- Log Analytics workspace with 365-day retention for long-term audit trail
- System-assigned identity on the policy assignment for RBAC-based remediation

---

## Cost Optimization

### ✅ Compliant
- Log Analytics on `PerGB2018` (consumption-based)
- Key Vault Premium is appropriately sized for sovereign HSM requirements

### ❌ Gaps
- No consumption budget on the resource group
- 365-day Log Analytics retention is significantly more expensive than the 30-day default — should be explicitly budgeted

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied consistently
- Policy assignment targets `usgovvirginia`, `usgovtexas`, `usgovarizona` — correct Azure Government region set
- Key Vault and Log Analytics named consistently with workload/environment convention
- Diagnostic setting on management group for governance audit trail

### ❌ Gaps
- `azurerm_management_group.main` referenced in diagnostic setting target but not defined in the visible code — dangling reference

---

## Performance Efficiency

### ✅ Compliant
- Allowed-locations policy is evaluated server-side at request time
- Key Vault Premium has built-in HSM backing with no client compute overhead

### ❌ Gaps
- No Key Vault access policy or RBAC assignment wired — Key Vault is deployed but no identities can currently access it
- No metric alert on Key Vault availability or throttling

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Dangling `azurerm_management_group.main` reference in diag setting | Define `azurerm_management_group.main` or point diag setting at the resource group |
| High | Key Vault has no access policies or RBAC assignments | Add `azurerm_key_vault_access_policy` or `azurerm_role_assignment` for the UAMI |
| Medium | No consumption budget | Add `azurerm_consumption_budget_resource_group` — 365-day retention makes cost monitoring essential |
| Low | Key Vault metric alert | Add `azurerm_monitor_metric_alert` for availability and throttling |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~85% | Initial assessment. Strong security posture with Key Vault Premium, purge protection, and region policy. Dangling management group reference and missing KV RBAC are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The tenant ID `00000000-0000-0000-0000-000000000000` in the Key Vault resource is a placeholder — replace with `data.azurerm_client_config.current.tenant_id` before deploying.
- The subscription ID `00000000-0000-0000-0000-000000000000` in the policy assignment is also a placeholder — replace with `data.azurerm_subscription.current.id`.
- For full Sovereign Landing Zone compliance, consider integrating the [Microsoft Sovereign Landing Zone accelerator](https://github.com/Azure/sovereign-landing-zone).
