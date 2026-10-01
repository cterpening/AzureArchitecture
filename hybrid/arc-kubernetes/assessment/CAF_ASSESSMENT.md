# CAF Assessment — Arc Kubernetes (Stub)

**Last assessed:** 2026-10-02
**Pattern:** `hybrid/arc-kubernetes/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ❌ 1/6 | ⚠️ Partial 4/6 |
| Security | ❌ 1/6 | ⚠️ Partial 4/6 |
| Cost Optimization | ❌ 1/4 | ⚠️ Partial 3/4 |
| Operational Excellence | ❌ 1/5 | ⚠️ Partial 4/5 |
| Performance Efficiency | ❌ 1/4 | ⚠️ Partial 3/4 |

**Sandbox score:** ~25% — near-empty stub; core Arc cluster resource absent; not deployable
**Production score (hardening applied):** ~72% — viable after full Arc cluster implementation with Flux and Policy extensions

---

## Reliability

### ✅ Compliant
- User-Assigned Identity (UAI) provisioned — service identity foundation
- `required_version` set — prevents provider drift
- Diagnostic intent present — observability pattern acknowledged

### ❌ Gaps
- **Critical:** `azurerm_arc_kubernetes_cluster` resource not declared — the primary deliverable of this pattern is absent. **Add Arc cluster resource with `SystemAssigned` MI and `agent_public_key_certificate`.**
- `local.resource_group_name` and `local.tags` undefined — all resources referencing these locals will fail at `terraform plan`. **Define all referenced locals.**
- No variables or outputs defined — no operator interface or output surface.
- No Flux GitOps extension — no continuous reconciliation without Flux.

---

## Security

### ✅ Compliant
- UAI provisioned — managed identity foundation present
- `required_version` set — reproducible provider pin

### ❌ Gaps
- **Critical:** No Arc cluster resource — no `SystemAssigned` MI can be assigned to a non-existent cluster. **Add `azurerm_arc_kubernetes_cluster` with MI.**
- Undefined locals will cause deployment failure — no security configuration can be applied. **Define all locals.**
- No Azure Policy extension — governance enforcement absent. **Add Azure Policy extension alongside Arc cluster.**
- No LAW or diagnostic settings — security event capture absent. **Add LAW + diagnostic settings.**

---

## Cost Optimization

### ✅ Compliant
- UAI provisioned — single identity avoids duplicate service principal costs

### ❌ Gaps
- **Critical:** No Arc cluster — pattern is non-functional; cost is $0 but also $0 business value. **Implement full Arc cluster.**
- No budget alert — Arc cluster management fees apply per connected cluster. **Add `azurerm_consumption_budget_resource_group`.**
- No guidance on Arc pricing model. **Document per-cluster-per-month cost in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- UAI provisioned — operational identity model
- `required_version` set — reproducible deployments

### ❌ Gaps
- **Critical:** Near-empty stub — Arc cluster resource, LAW, diagnostics all absent. **Implement complete pattern.**
- `local.resource_group_name` and `local.tags` undefined — will break plan. **Define all locals.**
- No variables or outputs. **Add `variables.tf` and `outputs.tf`.**
- No Flux GitOps extension. **Add Flux extension for GitOps-driven configuration management.**

---

## Performance Efficiency

### ✅ Compliant
- UAI provisioned — low-latency identity resolution

### ❌ Gaps
- **Critical:** No Arc cluster — no performance characteristics to evaluate. **Implement Arc cluster resource.**
- No Flux sync interval guidance. **Parameterise Flux sync interval for large GitOps repos.**
- No agent resource request/limit guidance. **Document Arc agent resource overhead in ARCHITECTURE.md.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | No Arc cluster resource | Add `azurerm_arc_kubernetes_cluster` with `SystemAssigned` MI + Flux extension + `agent_public_key_certificate` | [ ] |
| High | No LAW + diagnostic settings | Add Log Analytics workspace and diagnostic settings for Arc cluster | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| High | Undefined locals | Define `local.resource_group_name` and `local.tags` | [ ] |
| Medium | No Azure Policy extension | Add Azure Policy extension alongside Arc cluster | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~25% / ~72% | Initial full 5-pillar assessment. Pattern identified as near-empty stub requiring full Arc cluster implementation. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern is a skeleton/stub and is not deployable in its current state. Compare with `hybrid/arc-enabled-kubernetes/` which is a more complete implementation of the same pattern.
- The `arc-enabled-kubernetes` pattern should be used as the implementation reference — it includes Arc cluster + Flux + granular log categories + validated variables + random suffix.
- The `agent_public_key_certificate` must come from the `az connectedk8s connect` onboarding output and cannot be generated by Terraform alone — document the two-phase deployment (CLI onboarding + Terraform resource import or data source) in ARCHITECTURE.md.
