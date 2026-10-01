# CAF Assessment — Azure Orbital (Industry)

**Last assessed:** 2026-10-02
**Pattern:** `industry/azure-orbital/`
**Source:** https://learn.microsoft.com/en-us/azure/orbital/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ❌ 1/5 | ⚠️ Partial 3/5 |
| Security | ❌ 1/6 | ⚠️ Partial 4/6 |
| Cost Optimization | ❌ 1/4 | ⚠️ Partial 3/4 |
| Operational Excellence | ❌ 1/5 | ⚠️ Partial 3/5 |
| Performance Efficiency | ❌ 1/4 | ⚠️ Partial 2/4 |

**Sandbox score:** ~25% — near-empty stub; spacecraft and LAW undeclared; not deployable
**Production score (hardening applied):** ~63% — viable after spacecraft + contact profile + LAW implementation

---

## Reliability

### ✅ Compliant
- UAI provisioned — service identity foundation
- Diagnostic settings intent present — observability pattern acknowledged

### ❌ Gaps
- **Critical:** `azurerm_orbital_spacecraft` not declared — primary resource absent. **Add `azurerm_orbital_spacecraft` resource.**
- **Critical:** `azurerm_orbital_contact_profile` not declared — contact scheduling resource absent. **Add contact profile resource.**
- LAW undeclared in this file — diagnostic target missing. **Add `azurerm_log_analytics_workspace`.**
- Locals block not defined — referencing undefined locals will fail `terraform plan`. **Define all locals.**

---

## Security

### ✅ Compliant
- UAI provisioned — managed identity for Orbital operations

### ❌ Gaps
- **Critical:** Spacecraft + contact profile absent — no security configuration can target them. **Implement resources.**
- No LAW — security event capture absent. **Add LAW + diagnostic settings.**
- No RBAC role assignments for UAI. **Add role assignments scoped to Orbital resources.**
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**

---

## Cost Optimization

### ✅ Compliant
- UAI provisioned — single identity

### ❌ Gaps
- **Critical:** Non-functional stub — $0 cost, $0 value. **Implement complete pattern.**
- No budget alert — Orbital contact pricing is per-contact (can be significant for frequent contacts). **Add `azurerm_consumption_budget_resource_group`.**
- No contact scheduling cost guidance. **Document per-contact pricing and estimated monthly contact schedule in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- UAI provisioned — operational identity

### ❌ Gaps
- **Critical:** Near-empty stub — spacecraft, contact profile, LAW all absent. **Implement complete pattern.**
- Locals not defined — plan failure. **Define all locals.**
- No variables or outputs. **Add `variables.tf` and `outputs.tf`.**
- No contact scheduling automation. **Add contact scheduling automation or document manual scheduling procedure.**

---

## Performance Efficiency

### ✅ Compliant
- UAI — low-latency identity resolution

### ❌ Gaps
- **Critical:** No Orbital resources — performance cannot be assessed. **Implement spacecraft + contact profile.**
- No ground station selection guidance — choice of ground station affects contact window frequency and data throughput. **Document ground station selection in ARCHITECTURE.md.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | No spacecraft resource | Add `azurerm_orbital_spacecraft` with spacecraft parameters | [ ] |
| Critical | No contact profile | Add `azurerm_orbital_contact_profile` with network configuration | [ ] |
| High | No LAW + diagnostic settings | Add `azurerm_log_analytics_workspace` and diagnostic settings | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` (per-contact billing model) | [ ] |
| Medium | No contact scheduling automation | Add contact scheduling automation or document manual scheduling procedure | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~25% / ~63% | Initial full 5-pillar assessment. Pattern identified as near-empty stub requiring full Orbital resource implementation. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
