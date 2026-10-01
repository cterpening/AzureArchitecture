# CAF Assessment — devops/devtest-labs

**Date:** 2026-10-02
**Score:** ~48%
**Reference:** https://learn.microsoft.com/en-us/azure/devtest-labs/devtest-lab-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Broken diagnostic reference will cause plan failure |
| Security | ⚠️ | UAI provisioned; no private networking |
| Cost Optimization | ❌ | No budget alert; DevTest Labs VMs can run indefinitely |
| Operational Excellence | ⚠️ | VM count + size policy enforced; diagnostic setting broken |
| Performance Efficiency | ⚠️ | VM size policy set; no auto-shutdown policy resource |

---

## Strengths

- VM count and VM size policies enforced at the lab level
- User-assigned managed identity provisioned
- Full CAF tag set applied inline
- Diagnostic settings declared (though reference is broken)

---

## Gaps

- Diagnostic setting references `azurerm_dev_test_lab.main` but lab resource is `.this` — **will fail `terraform plan`**
- No private networking (no VNet integration)
- No budget alert — DevTest Labs VMs can accumulate hours indefinitely
- No auto-shutdown policy resource configured

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Fix diagnostic setting reference | Change `azurerm_dev_test_lab.main` → `azurerm_dev_test_lab.this` |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` — **high priority** due to unbounded VM running time |
| Medium | Add VNet integration | `azurerm_dev_test_virtual_network` linking lab to an existing VNet |
| Low | Add auto-shutdown policy | `azurerm_dev_test_policy` with `policy_type = "GalleryImageReference"` and daily shutdown schedule |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
