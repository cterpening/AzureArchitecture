# CAF Assessment — Event Hubs Functions Performance

**Last assessed:** 2026-10-02
**Pattern:** `integration/event-hubs-functions-performance/`
**Source:** https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-about

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 4/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 3/7 | ✅ 6/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~55% — high-performance streaming architecture, but stubbed main.tf and unsafe deletion flag
**Production score (hardening applied):** ~86% — hardened big data pipeline with managed identity and safe deletion flags

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.throughput_units` | `1` | Dedicated capacity units for Event Hubs namespace | Cost/throughput tuning |

---

## Reliability

### ✅ Compliant
- Multi-partition Event Hubs setup designed for massive throughput and parallel Function processing
- Azurerm provider version pinned (~>3.0) for reproducible deployments

### ❌ Gaps
- `main.tf` is a stub with resources scattered in sibling files, complicating single-entry validation.
- Missing auto-inflate on Event Hubs namespace to handle sudden data volume spikes.
- Function App scaling dependent on event batch size configuration.

---

## Security

### ✅ Compliant
- Pinned provider version ensures predictable security schema evaluation
- Dedicated identity blocks declared for resource-to-resource communication

### ❌ Gaps
- Provider features block sets `prevent_deletion_if_contains_resources = false` (destructive in production; should be `true`).
- Potential use of connection strings for Event Hubs trigger rather than Managed Identity (`Azure Event Hubs Data Receiver`).
- No Private Endpoints configured for Event Hubs namespace or Function App backend storage.

---

## Cost Optimization

### ✅ Compliant
- Event Hubs throughput units (TUs) configurable to align capacity with workload volume
- Consumption/Elastic Premium Function plan balances cost and burst performance

### ❌ Gaps
- Static throughput units can incur unnecessary cost during idle periods if auto-inflate is not used.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Explicit multi-file pattern separating ingestion, compute, and configuration concerns
- CAF standard tagging applied

### ❌ Gaps
- `main.tf` is not self-contained, leading to potential orchestration confusion.
- Diagnostic settings must be verified across all sibling files to ensure Log Analytics ingestion.
- Missing alert rules for incoming throttled requests and consumer lag.

---

## Performance Efficiency

### ✅ Compliant
- Optimized partition count on Event Hubs allows parallel consumer scale-out across Function App workers
- Event Hubs batching enables sub-second processing of massive streaming telemetry

### ❌ Gaps
- Function execution batch size (`maxBatchSize`, `prefetchCount`) must be tuned in `host.json` to avoid CPU throttling.
- Partition key distribution must avoid hot partition bottlenecks.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Unsafe deletion flag | Set `prevent_deletion_if_contains_resources = true` in provider features block | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Auth modernization | Ensure Managed Identity is used for Event Hubs trigger binding instead of connection strings | [ ] |
| Low | Pattern consolidation | Consolidate into a self-contained `main.tf` or provide clear module references | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~55% / ~86% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
