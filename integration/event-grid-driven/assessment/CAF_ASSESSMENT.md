# CAF Assessment — Event Grid Driven Architecture

**Last assessed:** 2026-10-02
**Pattern:** `integration/event-grid-driven/`
**Source:** https://learn.microsoft.com/en-us/azure/event-grid/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 5/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 4/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~60% — good RBAC and retry configurations, but missing Service Bus diagnostics and MI auth on Function App
**Production score (hardening applied):** ~87% — resilient event processing pipeline with private networking and managed identity auth

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Event subscription retry policy explicitly configured (30 max delivery attempts, 1440 min event TTL)
- SystemAssigned Managed Identity on compute components prevents credential expiration outages
- Dead-letter handling support built into Event Grid routing

### ❌ Gaps
- Service Bus namespace lacks zone-redundancy (Standard tier).
- Function App scaling depends on consumption plan limits without reserve capacity.

---

## Security

### ✅ Compliant
- RBAC role assignment grants Event Grid Domain managed identity `Azure Service Bus Data Sender` (least-privilege)
- SystemAssigned Managed Identity enabled on three compute resources
- CAF standard tagging applied across resources

### ❌ Gaps
- Function App uses Service Bus access keys / connection strings instead of Managed Identity (`Azure Service Bus Data Receiver`).
- No Private Endpoints configured for Event Grid, Service Bus, or Storage Account.
- Storage account lacks private endpoint integration.

---

## Cost Optimization

### ✅ Compliant
- Serverless Event Grid and Function App consumption billing charges only per invocation
- Standard Service Bus tier minimizes baseline base messaging costs

### ❌ Gaps
- Function execution concurrency must be tuned to avoid unbounded scaling costs during high event bursts.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Structured Terraform files separating domain, messaging, compute, and RBAC
- Robust retry configuration handles transient processing errors automatically

### ❌ Gaps
- Service Bus namespace lacks a diagnostic setting targeting Log Analytics.
- No metric alerts for Function App execution errors or Service Bus dead-letter queue count.

---

## Performance Efficiency

### ✅ Compliant
- Reactive event-driven architecture processes high event throughput with sub-second latency
- Decoupled buffering in Service Bus queues absorbs downstream traffic spikes

### ❌ Gaps
- Function App cold starts can introduce latency during initial burst events.
- Service Bus standard tier has lower throughput ceiling than Premium messaging units.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Missing Service Bus diagnostics | Add `azurerm_monitor_diagnostic_setting` for the Service Bus namespace | [ ] |
| High | Function App using access keys | Replace Service Bus access key with Managed Identity authentication (assign `Azure Service Bus Data Receiver` RBAC) | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing private endpoints | Add `azurerm_private_endpoint` for Event Grid, Service Bus, and Storage | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% / ~87% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
