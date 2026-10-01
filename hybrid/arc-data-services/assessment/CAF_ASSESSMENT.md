# CAF Assessment — Arc Data Services

**Last assessed:** 2026-10-02
**Pattern:** `hybrid/arc-data-services/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-arc/data/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ❌ 2/5 | ⚠️ Partial 3/5 |
| Security | ⚠️ Partial 2/6 | ⚠️ Partial 4/6 |
| Cost Optimization | ❌ 1/4 | ⚠️ Partial 3/4 |
| Operational Excellence | ⚠️ Partial 2/5 | ⚠️ Partial 4/5 |
| Performance Efficiency | ⚠️ Partial 2/4 | ✅ 3/4 |

**Sandbox score:** ~35% — ARM escape hatch pattern is correct but critical diagnostic target bug and placeholder values make this non-functional
**Production score (hardening applied):** ~68% — viable after diagnostic fix and custom location population

---

## Reliability

### ✅ Compliant
- ARM template escape hatch correctly used for unsupported Terraform provider resources — pragmatic approach for Arc data controller
- Log Analytics workspace provisioned — monitoring infrastructure present
- User-Assigned Identity (UAI) provisioned — service identity for Arc operations
- CAF tags applied — resource attribution

### ❌ Gaps
- **Critical:** Diagnostic setting targets `azurerm_arc_machine` but the resource being diagnosed is an Arc data controller — wrong target type. **Fix diagnostic target to match the actual data controller resource.**
- No SQL MI or PostgreSQL Arc resources defined — data services layer is absent. **Add `azurerm_arc_data_services_data_controller` (if GA) or complete ARM template with SQL MI / PostgreSQL instances.**

---

## Security

### ✅ Compliant
- UAI provisioned — Arc data services run under a defined managed identity
- LAW provisioned — security event aggregation available
- CAF tags with DataClassification support

### ❌ Gaps
- **Critical:** Broken diagnostic target type — security audit logging will target wrong resource. **Fix diagnostic target.**
- ARM template has placeholder `custom_location` value — data controller cannot deploy to correct location. **Populate ARM template with real custom location resource ID.**
- No private endpoint or network isolation for Arc data services. **Plan network isolation strategy for Arc data controller.**
- No budget alert for Arc data service licensing costs. **Add `azurerm_consumption_budget_resource_group`.**

---

## Cost Optimization

### ✅ Compliant
- UAI provisioned — single identity avoids duplicate service principal costs
- LAW provisioned — centralised logging avoids per-service workspace costs

### ❌ Gaps
- No budget alert — Arc SQL MI licensing is pay-per-vCore; costs can be significant. **Add `azurerm_consumption_budget_resource_group`.**
- ARM placeholder values mean nothing is deployed — actual cost is $0 until fixed. **Populate real values to enable cost tracking.**

---

## Operational Excellence

### ✅ Compliant
- ARM escape hatch — correct pattern for unsupported Terraform provider resources
- LAW provisioned — operational event capture available
- UAI provisioned — consistent identity model

### ❌ Gaps
- **Critical:** Diagnostic target type mismatch — operational logging misconfigured. **Fix diagnostic target to Arc data controller resource type.**
- ARM template placeholder `custom_location` — deployment will fail or create resources in wrong location. **Replace placeholder with real parameterised `custom_location` ID.**
- No `variables.tf` / `outputs.tf` — no operator interface or output surface. **Add variables for `custom_location_id`, `namespace`, and `connection_mode`.**

---

## Performance Efficiency

### ✅ Compliant
- ARM template approach correctly bypasses Terraform provider limitations — avoids resource drift
- LAW provisioned for performance metric collection

### ❌ Gaps
- No SQL MI or PostgreSQL Arc instances — performance characteristics cannot be evaluated. **Complete Arc data services configuration.**
- No `connection_mode` setting visible — DirectMode vs IndirectMode has significant performance implications. **Document and parameterise `connection_mode`.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Wrong diagnostic target type | Fix diagnostic resource target to match Arc data controller resource type | [ ] |
| High | ARM template placeholder custom_location | Populate ARM template with real parameterised `custom_location` resource ID | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No Arc data services resources | Add `azurerm_arc_data_services_data_controller` (GA) or complete ARM template with SQL MI / PostgreSQL | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~35% / ~68% | Initial full 5-pillar assessment. Broken diagnostic target and ARM placeholder values identified as critical gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `azurerm_arc_machine` diagnostic target is a category error — Arc data controllers are a different resource type from Arc machines. The diagnostic setting must reference the data controller's resource ID, which is typically deployed via ARM template.
- `custom_location` in Arc data services refers to a specific Azure Arc custom location resource that maps to a Kubernetes namespace on the Arc-enabled cluster. This must be provisioned before the data controller can deploy.
- DirectMode (requires direct Azure connectivity) vs IndirectMode (air-gapped) is a fundamental architecture decision that affects connectivity, feature availability, and cost — parameterise and document this choice.
