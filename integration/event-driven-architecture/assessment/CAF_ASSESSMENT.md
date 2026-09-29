# CAF Assessment — Event-Driven Architecture on Azure

**Last assessed:** 2026-09-29
**Pattern:** `integration/event-driven-architecture/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardened) |
|---|---|---|
| Reliability | ⚠️ Partial 5/8 | ✅ 7/8 |
| Security | ✅ 7/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ⚠️ Partial 4/6 | ✅ 5/6 |

**Sandbox score:** ~72%
**Production score:** ~87%

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on Function Apps and Logic Apps
- RBAC role assignments (Service Bus, Event Grid, Storage)
- Diagnostic settings on all major resources
- Key Vault for secrets
- Dead-letter queue configuration on Service Bus

### ❌ Gaps
- No availability zone on Service Bus Premium, Event Hubs, or Function App
- No geo-disaster recovery on Service Bus (paired namespace)
- No Event Hubs checkpoint store for exactly-once processing documented
- No retry policy on Logic Apps documented

---

## Security

### ✅ Compliant
- System-assigned managed identity on all compute resources
- RBAC role assignments (Service Bus Data Sender/Receiver, Event Hubs Data Owner)
- Key Vault with RBAC, soft delete, purge protection
- All 6 mandatory CAF tags with defaults
- Diagnostic settings comprehensive

### ❌ Gaps
- No private endpoints on Service Bus, Event Hubs, or Function Apps

---

## Cost Optimization

### ✅ Compliant
- Function App on Consumption plan (pay-per-event)
- Service Bus SKU configurable (Standard/Premium)
- Event Hubs throughput units configurable
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert (event-driven systems can have unpredictable message volumes)
- Service Bus Premium vs Standard cost trade-off not documented
- No auto-inflate on Event Hubs

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Service Bus, Event Hubs, Function Apps, Logic Apps, Key Vault
- Application Insights on Function Apps
- Dead-letter queue for failed message analysis
- All 6 CAF tags present
- README and ARCHITECTURE.md present

### ❌ Gaps
- No alert on dead-letter queue depth (critical for event-driven systems)

---

## Performance Efficiency

### ✅ Compliant
- Function App Consumption plan scales with event volume
- Event Hubs partitioning configurable
- Service Bus sessions for ordered processing

### ❌ Gaps
- No Event Hubs auto-inflate for throughput spikes
- No Function App concurrency / batch size configuration documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No dead-letter alert | Add `azurerm_monitor_metric_alert` for Service Bus dead-letter count |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No private endpoints | Add private endpoints for Service Bus and Event Hubs |
| Medium | No geo-DR for Service Bus | Add `azurerm_servicebus_namespace_disaster_recovery_config` option |
| Medium | No AZ on Service Bus | Document Premium SKU zone-redundant option |
| Low | No Event Hubs auto-inflate | Add `auto_inflate_enabled = true` variable option |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 72% / 87% | Initial assessment. Phase 5 partial data incorporated. No IaC changes — gaps in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
