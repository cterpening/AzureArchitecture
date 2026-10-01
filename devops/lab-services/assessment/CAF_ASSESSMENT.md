# CAF Assessment — devops/lab-services

**Date:** 2026-10-02
**Score:** ~32%
**Reference:** https://learn.microsoft.com/en-us/azure/lab-services/lab-services-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Lab resource not declared; broken reference |
| Security | ❌ | No private networking; no lab plan with network profile |
| Cost Optimization | ❌ | No budget alert; Lab Services VMs have per-hour cost |
| Operational Excellence | ⚠️ | UAI provisioned; LAW deployed; `required_version` set |
| Performance Efficiency | ❌ | No lab or schedule configured |

---

## Strengths

- User-assigned managed identity provisioned
- Log Analytics Workspace deployed
- `required_version` constraint set
- Full CAF tag set applied

---

## Gaps

- Stub — `azurerm_lab_service_lab` not declared; reference is broken — **will fail `terraform plan`**
- No lab plan or schedule resource configured
- No private networking (no lab plan network profile)
- No budget alert — Lab Services VMs accrue per-hour cost
- No auto-stop schedule to limit cost exposure

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add Lab Service Lab | `azurerm_lab_service_lab` with lab plan reference and VM image/SKU configuration |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` — **high priority** due to per-hour VM cost |
| Medium | Add VNet connection | Configure network profile on lab plan for private VNet access |
| Low | Add auto-stop schedule | `azurerm_lab_service_schedule` with daily stop time to limit idle VM cost |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
