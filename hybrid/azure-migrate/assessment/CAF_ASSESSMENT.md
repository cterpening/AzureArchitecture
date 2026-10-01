# CAF Assessment — Azure Migrate (Stub)

**Last assessed:** 2026-10-02
**Pattern:** `hybrid/azure-migrate/`
**Source:** https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ❌ 1/5 | ⚠️ Partial 3/5 |
| Security | ❌ 1/5 | ⚠️ Partial 3/5 |
| Cost Optimization | ❌ 1/4 | ⚠️ Partial 3/4 |
| Operational Excellence | ❌ 1/5 | ⚠️ Partial 3/5 |
| Performance Efficiency | ❌ 1/4 | ⚠️ Partial 2/4 |

**Sandbox score:** ~25% — near-empty stub; migrate project absent; not deployable
**Production score (hardening applied):** ~70% — viable after migrate project + LAW + dependency agent implementation

---

## Reliability

### ✅ Compliant
- User-Assigned Identity (UAI) provisioned — service identity for Migrate operations
- `required_version` set — provider version pinned
- Diagnostic intent present — observability pattern acknowledged

### ❌ Gaps
- **Critical:** `azurerm_migrate_project` not declared — the primary deliverable of this pattern is absent. **Add `azurerm_migrate_project` resource.**
- No `azurerm_log_analytics_workspace` in this file — monitoring infrastructure absent. **Add LAW for Migrate assessment data.**
- No assessment project resource — discovery and assessment capability absent. **Add discovery/assessment configuration.**

---

## Security

### ✅ Compliant
- UAI provisioned — managed identity for Migrate service operations
- `required_version` set — provider pin prevents unvalidated upgrades

### ❌ Gaps
- **Critical:** No Migrate project — no security configuration can target a non-existent project. **Implement `azurerm_migrate_project`.**
- No LAW — security event capture absent. **Add `azurerm_log_analytics_workspace` with diagnostic settings.**
- No private endpoint for Migrate project — assessment traffic over public internet. **Plan private endpoint for Migrate project in isolated environments.**
- No RBAC role assignments for Migrate Contributor/Reader. **Add role assignments scoped to Migrate project.**

---

## Cost Optimization

### ✅ Compliant
- UAI provisioned — single identity avoids duplicate costs

### ❌ Gaps
- **Critical:** Non-functional stub — pattern has no business value until Migrate project is added. **Implement complete pattern.**
- No budget alert — Migrate + dependency agent licensing has per-server costs. **Add `azurerm_consumption_budget_resource_group`.**
- No guidance on Migrate pricing model (per-server assessment vs replication). **Document cost model in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- UAI provisioned — operational identity
- `required_version` set — reproducible deployments

### ❌ Gaps
- **Critical:** Near-empty stub — migrate project, assessment, LAW all absent. **Implement complete pattern.**
- No variables or outputs defined. **Add `variables.tf` and `outputs.tf`.**
- No dependency agent solution. **Add `ContainerInsights` or `ServiceMap` solution to LAW for dependency mapping.**
- No runbook for migration workflow. **Document in ARCHITECTURE.md.**

---

## Performance Efficiency

### ✅ Compliant
- UAI provisioned — low-latency identity resolution

### ❌ Gaps
- **Critical:** No Migrate project — no performance assessment capability. **Implement migrate project.**
- No dependency agent — without ServiceMap or AMA, dependency analysis is unavailable for right-sizing assessments. **Add dependency agent solution to LAW.**
- No performance data collection configuration. **Document appliance performance data collection settings in ARCHITECTURE.md.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | No Migrate project | Add `azurerm_migrate_project` resource | [ ] |
| High | No LAW + diagnostic settings | Add `azurerm_log_analytics_workspace` and diagnostic settings | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No dependency agent solution | Add `ContainerInsights` or `ServiceMap` solution to LAW for dependency mapping | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~25% / ~70% | Initial full 5-pillar assessment. Pattern identified as near-empty stub requiring full Migrate project implementation. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- `azurerm_migrate_project` in the AzureRM Terraform provider provisions the Azure Migrate project hub (a logical container). Discovery projects and assessments are separate child resources — plan the full hierarchy: project → discovery project → assessment.
- The Azure Migrate appliance (on-premises collector VM) is not provisioned by Terraform — it is downloaded and configured manually or via ARM template. Document the two-phase setup in ARCHITECTURE.md.
- ServiceMap (`azurerm_log_analytics_solution` with `solution_name = "ServiceMap"`) provides application dependency visualisation that is required for grouping VMs into migration waves. This is a prerequisite for accurate migration planning.
