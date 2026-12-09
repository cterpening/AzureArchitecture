# CAF Assessment — APIM Event Grid Fanout

**Last assessed:** 2026-10-02 (scores). Webhook inputs and Terraform bindings reviewed 2026-12-08.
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

**Original sandbox score:** ~45% at the October assessment. The December review covers secure webhook inputs and local template validation.
**Original production estimate with hardening:** ~78% at the October assessment.

---

## What the feature flags do and why

| Input | Default | Behavior |
|---|---|---|
| `webhook_urls` | `{}` | Terraform creates one subscription per supplied handler slot. |
| `enable_monitoring` | `true` | Terraform creates an APIM diagnostic setting and workspace. |
| `environment` | `dev` | Sets the environment tag and resource name suffix. |

---

## Reliability

### ✅ Compliant
- Event Grid fan-out architecture provides decoupled asynchronous message distribution across multiple subscribers
- SystemAssigned Managed Identity enabled on APIM and Event Grid topic

### ❌ Gaps
- Developer SKU lacks SLA and multi-region/AZ support.
- Webhook subscriptions are opt-in and use Event Grid’s default retry policy. An explicit dead-letter destination remains an operator decision.

---

## Security

### ✅ Compliant
- SystemAssigned Managed Identity on both APIM and Event Grid topic for identity-based access
- Full CAF tag set applied across resources including data classification
- TLS enforced across API Management endpoints

### ❌ Gaps
- Callback URLs can contain access tokens. Restrict access to Terraform plans and state and inject the URLs from a secret store.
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
| Critical | Terraform monitoring references | Both resources resolve during the local provider validation and mock plans. | [x] |
| High | Configurable webhook endpoints | Endpoints are operator-supplied HTTPS inputs. Unused handler slots create no subscriptions. | [x] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Developer SKU SLA limitation | Upgrade APIM to Standard_v2 or Premium SKU for production SLA and scaling | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~45% / ~78% | Initial 5-pillar CAF assessment. |
| B | 2026-12-08 | Repository validation | Scores retained | Rechecked webhook configuration and Terraform references locally. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
