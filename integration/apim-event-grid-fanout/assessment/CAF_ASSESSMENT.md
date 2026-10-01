# CAF Assessment — APIM Event Grid Fanout

**Last assessed:** 2026-10-02
**Pattern:** `integration/apim-event-grid-fanout/`
**Source:** https://learn.microsoft.com/en-us/azure/event-grid/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 2/7 | ⚠️ Partial 4/7 |
| Security | ⚠️ Partial 4/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 2/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~45% — broken Terraform references and hardcoded placeholders prevent functional deployment
**Production score (hardening applied):** ~78% — stable once references are fixed, webhooks parameterized, and Standard tier adopted

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Event Grid fan-out architecture provides decoupled asynchronous message distribution across multiple subscribers
- SystemAssigned Managed Identity enabled on APIM and Event Grid topic

### ❌ Gaps
- Broken Terraform references (`.main` vs `.this`) will cause deployment failures (`terraform plan`/`apply`).
- Developer SKU lacks SLA and multi-region/AZ support.
- Webhook subscriptions use placeholder endpoints without retry/dead-letter configurations.

---

## Security

### ✅ Compliant
- SystemAssigned Managed Identity on both APIM and Event Grid topic for identity-based access
- Full CAF tag set applied across resources including data classification
- TLS enforced across API Management endpoints

### ❌ Gaps
- Hardcoded `example.com` placeholder URLs expose security and routing ambiguity.
- No private endpoints configured for Event Grid topic or APIM gateway.
- Missing Key Vault for storing webhook validation tokens or subscription keys.

---

## Cost Optimization

### ✅ Compliant
- Event Grid serverless billing model charges only per million operations
- Developer APIM SKU minimizes base costs in non-production environments

### ❌ Gaps
- Developer SKU is not suitable for production scaling.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- CAF-compliant tagging strategy defined in locals
- Event Grid topic and subscription decoupling facilitates independent microservice operations

### ❌ Gaps
- Diagnostic setting targets `.main` while APIM is named `.this` (broken reference).
- Log Analytics Workspace references `.main` Resource Group which does not exist (broken reference).
- No monitoring alerts configured for Event Grid delivery failures or dead-letter events.

---

## Performance Efficiency

### ✅ Compliant
- Event Grid fan-out provides high-throughput event distribution with minimal latency
- Asynchronous offloading prevents APIM request blocking

### ❌ Gaps
- APIM Developer SKU is throughput-capped at 1 unit with no auto-scaling.
- Webhook endpoints lack batching and concurrency configuration.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken Terraform references | Fix `.main` → `.this` references in diagnostic settings and LAW resource group bindings | [ ] |
| High | Hardcoded webhook endpoints | Replace `example.com` webhook URLs with configurable variables or real endpoints with dead-lettering | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Developer SKU SLA limitation | Upgrade APIM to Standard_v2 or Premium SKU for production SLA and scaling | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~45% / ~78% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
