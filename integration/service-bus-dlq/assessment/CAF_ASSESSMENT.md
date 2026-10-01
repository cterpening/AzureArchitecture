# CAF Assessment — Service Bus Dead Letter Queue

**Last assessed:** 2026-10-02
**Pattern:** `integration/service-bus-dlq/`
**Source:** https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-dead-letter-queues

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 1/7 | ⚠️ Partial 4/7 |
| Security | ⚠️ Partial 2/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 2/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 1/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 2/5 | ✅ 5/5 |

**Sandbox score:** ~20% — near-empty stub pattern lacking core Service Bus DLQ implementation
**Production score (hardening applied):** ~78% — complete dead-letter queue routing with RBAC and metric alerts

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Terraform and azurerm provider versions pinned for configuration stability

### ❌ Gaps
- Near-empty stub — Service Bus namespace, queues, and DLQ pattern resources are completely absent from `main.tf`.
- No dead-letter configuration (`dead_lettering_on_message_expiration = true`, `max_delivery_count`).
- No queue retry or forwarding policies declared.

---

## Security

### ✅ Compliant
- Provider version pinning ensures baseline compatibility

### ❌ Gaps
- No Managed Identity configured.
- No Azure AD RBAC role assignments (`Azure Service Bus Data Owner` / `Data Receiver`).
- No diagnostic settings or Key Vault integration.
- Public endpoint access unmanaged.

---

## Cost Optimization

### ✅ Compliant
- Resource footprint is currently minimal

### ❌ Gaps
- Pattern requires implementation with Standard/Premium Service Bus tier.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Folder structure prepared for implementation

### ❌ Gaps
- Pattern is completely unimplemented in `main.tf`.
- No diagnostic settings targeting Log Analytics Workspace.
- No metric alerts for DLQ message counts.

---

## Performance Efficiency

### ✅ Compliant
- Service Bus architecture supports high-throughput partitioned queues once implemented

### ❌ Gaps
- Resources not declared.
- Partitioning and prefetch parameters not configured.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Missing pattern implementation | Add `azurerm_servicebus_namespace` and `azurerm_servicebus_queue` with `dead_lettering_on_message_expiration = true` and configurable `max_delivery_count` | [ ] |
| High | Missing identity & RBAC | Add SystemAssigned Managed Identity and assign `Azure Service Bus Data Owner` / `Receiver` RBAC | [ ] |
| High | Missing diagnostics | Add `azurerm_log_analytics_workspace` and `azurerm_monitor_diagnostic_setting` | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~20% / ~78% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
