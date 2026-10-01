# CAF Assessment — Container Apps Dapr

**Last assessed:** 2026-10-02
**Pattern:** `compute/container-apps-dapr/`
**Source:** https://learn.microsoft.com/en-us/azure/container-apps/dapr-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ✅ Compliant | 5/6 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 23/33 checks passed (~70%)

---

## Reliability

### ✅ Compliant
- Secretless Dapr pub/sub configuration using managed identity (`azureClientId`)
- Horizontal autoscaling on both publisher (1–3) and processor (1–5) replicas
- Service Bus topic/subscription for reliable async messaging
- Diagnostic settings on processor container app

### ❌ Gaps
- ACR Basic SKU — no private endpoint, no geo-replication
- No private endpoint for Service Bus
- Diagnostic setting only on processor app — publisher app not monitored

---

## Security

### ✅ Compliant
- UserAssigned identity for ACR Pull and Service Bus Data Owner (no connection strings)
- Secretless Dapr component using `azureClientId` metadata
- Diagnostic settings on processor app
- All 6 mandatory CAF tags present

### ❌ Gaps
- ACR Basic SKU does not support private link
- No private endpoint for Service Bus
- No VNet injection for Container App Environment
- Publisher app has no diagnostic settings

---

## Cost Optimization

### ✅ Compliant
- Serverless Container Apps billing (pay-per-execution)
- Publisher (1–3) and processor (1–5) autoscaling — no idle waste
- Scale-to-zero capability
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Secretless Dapr component configuration is a reference implementation
- Distinct replica policies per microservice role
- RBAC assignments explicitly defined
- All 6 CAF tags present

### ❌ Gaps
- No diagnostic settings on publisher app

---

## Performance Efficiency

### ✅ Compliant
- Event-driven autoscaling for both producer and consumer
- Service Bus for reliable pub/sub decoupling
- Microservice separation with independent scaling

### ❌ Gaps
- No VNet injection — Dapr sidecar and Service Bus communicate over public network
- ACR Basic SKU limits pull parallelism under heavy scale events

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | ACR Basic SKU | Upgrade to Standard SKU (`sku = "Standard"`) to enable private link support |
| Medium | Publisher diagnostics | Add `azurerm_monitor_diagnostic_setting` for publisher Container App |
| Medium | No VNet injection | Add `infrastructure_subnet_id` to Container App Environment for network isolation |
| Low | No Service Bus PE | Add `azurerm_private_endpoint` for Service Bus namespace after VNet injection |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~70% | Initial assessment. Secretless Dapr pattern is reference-quality; ACR SKU and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The secretless Dapr component using `azureClientId` metadata is a reference implementation for service-bus-based Dapr components — use this pattern as a model for all Dapr Pub/Sub components.
