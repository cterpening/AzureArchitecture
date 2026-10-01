# CAF Assessment — Azure Operator Nexus (Industry)

**Last assessed:** 2026-10-02
**Pattern:** `industry/azure-operator-nexus/`
**Source:** https://learn.microsoft.com/en-us/azure/operator-nexus/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 2/6 | ✅ 4/6 |
| Security | ⚠️ Partial 2/6 | ✅ 4/6 |
| Cost Optimization | ⚠️ Partial 2/4 | ✅ 3/4 |
| Operational Excellence | ⚠️ Partial 2/5 | ✅ 4/5 |
| Performance Efficiency | ⚠️ Partial 2/4 | ✅ 3/4 |

**Sandbox score:** ~32% — ARM escape hatch approach is correct; broken references and placeholder values prevent deployment
**Production score (hardening applied):** ~72% — viable after reference fixes, real ARM parameter values, and budget alert

---

## Reliability

### ✅ Compliant
- ARM template escape hatch correctly used for unsupported Terraform provider resources — pragmatic approach for Operator Nexus
- UAI provisioned — service identity for Nexus operations
- Tags propagated into ARM template body — consistent tagging

### ❌ Gaps
- **Critical:** Multiple broken `.main` references (UAMI, LAW, diagnostic setting) — **will fail `terraform plan`**. **Fix all `.main` → correct resource name references.**
- ARM template has placeholder values (`custom-location`, `rack-id`) — deployment will fail or create misconfigured resources. **Replace all placeholders with real parameterised values.**

---

## Security

### ✅ Compliant
- UAI provisioned — managed identity for Nexus operations
- ARM template approach — correct for unsupported resources without Terraform provider support

### ❌ Gaps
- **Critical:** Broken `.main` references — security logging non-functional. **Fix all references.**
- ARM placeholder values (`custom-location`, `rack-id`) — resources deployed to wrong location/rack. **Parameterise all ARM template inputs.**
- No private networking configuration — Nexus network fabric not configured. **Add network fabric configuration for Nexus connectivity.**
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**

---

## Cost Optimization

### ✅ Compliant
- UAI provisioned — single identity avoids duplicate costs
- ARM template reuses existing LAW — no duplicate workspace

### ❌ Gaps
- No budget alert — Operator Nexus bare-metal infrastructure has high per-node costs. **Add `azurerm_consumption_budget_resource_group`.**
- ARM placeholder values mean no real resources are deployed — cost is $0 until fixed. **Replace placeholders with real values.**

---

## Operational Excellence

### ✅ Compliant
- ARM escape hatch — correct pattern for unsupported provider resources
- UAI provisioned — consistent identity model
- Tags propagated into ARM template — tagging consistency

### ❌ Gaps
- **Critical:** Multiple `.main` reference bugs — pattern non-deployable. **Fix all broken references.**
- ARM template placeholder values — will deploy to wrong location/rack. **Parameterise all ARM inputs.**
- No variables or outputs defined. **Add `variables.tf` for `custom_location_id`, `rack_id`, and other ARM parameters.**

---

## Performance Efficiency

### ✅ Compliant
- ARM template approach — avoids Terraform provider limitations for Nexus resources
- UAI provisioned — low-latency credential resolution

### ❌ Gaps
- No network fabric configuration — Nexus performance is tightly coupled to fabric configuration. **Add network fabric configuration.**
- No performance tier or SKU parameterisation for Nexus bare-metal. **Parameterise Nexus instance sizing.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Multiple broken `.main` references | Fix UAMI, LAW, and diagnostic setting references to correct resource names | [ ] |
| High | ARM template placeholder values | Replace `custom-location` and `rack-id` placeholders with real parameterised values | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No network fabric configuration | Add Nexus network fabric configuration for connectivity | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~32% / ~72% | Initial full 5-pillar assessment. Broken references and ARM placeholder values identified as blocking issues. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
