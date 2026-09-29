# CAF Assessment — Serverless API with Azure Functions and API Management

**Last assessed:** 2026-09-29
**Pattern:** `integration/serverless-api/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/serverless/web-app
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardened) |
|---|---|---|
| Reliability | ⚠️ Partial 4/8 | ✅ 6/8 |
| Security | ⚠️ Partial 5/8 | ✅ 7/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ⚠️ Partial 4/6 | ✅ 5/6 |

**Sandbox score:** ~67%
**Production score:** ~84%

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on Function App
- Key Vault for secret management
- Diagnostic settings on Function App and APIM
- Log Analytics workspace
- App Insights for Function App health

### ❌ Gaps
- No availability zone configuration on App Service Plan or APIM
- No APIM multi-region deployment
- No retry/circuit breaker policy in APIM documented
- No Function App minimum instance count (cold start risk)

---

## Security

### ✅ Compliant
- System-assigned managed identity
- Key Vault with RBAC authorization
- Diagnostic settings comprehensive
- All 6 mandatory CAF tags with defaults
- APIM with subscription key enforcement

### ❌ Gaps
- No private endpoints on Function App, APIM, or Key Vault (all public)
- No RBAC role assignments (Function App accesses Key Vault by identity but no explicit `azurerm_role_assignment`)
- No VNet integration for Function App

---

## Cost Optimization

### ✅ Compliant
- Function App on Consumption plan (pay-per-execution)
- APIM Developer SKU for non-production
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert
- APIM Developer SKU has no SLA — production requires Standard/Premium (significant cost jump, not documented)
- No Function App execution quota / throttling documented

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Function App, APIM, Key Vault
- Application Insights with sampling
- All 6 CAF tags
- README and ARCHITECTURE.md present

### ❌ Gaps
- No APIM alert on 5xx rate or latency threshold

---

## Performance Efficiency

### ✅ Compliant
- Consumption plan autoscales to demand
- APIM caching policy documented
- Application Insights for performance tracking

### ❌ Gaps
- No premium plan option for VNet integration or pre-warmed instances
- No APIM throttling policy example

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No private endpoints | Add `azurerm_private_endpoint` for Function App + APIM; add VNet integration |
| High | No RBAC assignments | Add explicit `azurerm_role_assignment` for Key Vault Secrets User |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No APIM alert | Add metric alert for APIM 5xx and p99 latency |
| Medium | APIM SKU guidance | Document Developer vs Standard vs Premium trade-offs in README |
| Low | No AZ config | Document APIM zone-redundant deployment (Premium SKU required) |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 67% / 84% | Initial assessment. Phase 5 partial data incorporated. No IaC changes — gaps in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
