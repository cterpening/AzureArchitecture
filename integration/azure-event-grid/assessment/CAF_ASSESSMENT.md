# CAF Assessment — Azure Event Grid

**Last assessed:** 2026-10-02
**Pattern:** `integration/azure-event-grid/`
**Source:** https://learn.microsoft.com/en-us/azure/event-grid/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/7 | ⚠️ Partial 5/7 |
| Security | ⚠️ Partial 4/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 2/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~42% — invalid diagnostic target resource type and broken RG references
**Production score (hardening applied):** ~79% — solid event-driven pipeline with private networking and storage hardening

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.location` | `"eastus2"` | Azure region deployment target | Region-specific |

---

## Reliability

### ✅ Compliant
- End-to-end event subscription routing configured from Event Grid topic to Storage Queue
- Event Grid provides native high availability and automatic 24-hour retry policies with exponential backoff

### ❌ Gaps
- Terraform configuration contains broken references (`.main` vs `.this`) preventing execution.
- No dead-letter destination configured on the event subscription.
- Storage account lacks multi-region geo-redundancy (uses LRS).

---

## Security

### ✅ Compliant
- Storage account enforces `min_tls_version = "TLS1_2"`
- CAF standard tagging applied across resources including data classification
- System-assigned identity ready for role assignments

### ❌ Gaps
- Diagnostic setting targets `azurerm_eventgrid_domain.main` which is not defined (wrong resource type).
- Storage account network rules default to allow public traffic without private endpoints.
- Event Grid topic allows public network access.

---

## Cost Optimization

### ✅ Compliant
- Pure pay-per-operation model for Event Grid (first 100k operations free/month)
- Standard LRS storage keeps baseline costs minimal

### ❌ Gaps
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**
- Unbounded queue growth without TTL or cleanup policy can accumulate storage costs.

---

## Operational Excellence

### ✅ Compliant
- Standard CAF tagging applied in locals
- Clean separation between event ingestion and queue consumption

### ❌ Gaps
- Diagnostic setting target is invalid (`azurerm_eventgrid_domain.main` vs `azurerm_eventgrid_topic.this`).
- UAMI and LAW reference `.main` RG which does not exist (`.this` is used).
- No alerts for dead-letter counts or dropped events.

---

## Performance Efficiency

### ✅ Compliant
- Sub-second event delivery for millions of events per second
- Decoupled asynchronous architecture prevents client blocking

### ❌ Gaps
- Storage Queue delivery throughput is limited compared to Event Hubs or Service Bus for massive burst events.
- Batching parameters on event subscriptions are not tuned.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken references & wrong target type | Fix all broken references (`.main` → `.this`) and update diagnostic target type to `azurerm_eventgrid_topic.this` | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing private networking | Add private endpoint for Event Grid topic and set Storage `network_rules` `default_action = "Deny"` | [ ] |
| Low | Missing dead-lettering | Configure dead-letter blob storage destination on the Event Grid subscription | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~42% / ~79% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
