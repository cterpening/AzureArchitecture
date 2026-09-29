# CAF Assessment — Container Apps Microservices

**Last assessed:** 2026-09-29
**Pattern:** `compute/container-apps-microservices/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardened) |
|---|---|---|
| Reliability | ⚠️ Partial 5/8 | ✅ 7/8 |
| Security | ✅ 7/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 7/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/6 | ✅ 6/6 |

**Sandbox score:** ~77%
**Production score:** ~91%

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on Container Apps
- RBAC role assignments (Container Registry, Key Vault, Service Bus)
- Diagnostic settings on Container Apps Environment, Container Registry, Key Vault
- Log Analytics workspace
- Container Apps Environment with zone-redundant option available

### ❌ Gaps
- No minimum replica count set (default 0 — cold start latency)
- No availability zone configuration on Container Apps Environment
- No health probe customization per container app
- No Dapr state store redundancy documented

---

## Security

### ✅ Compliant
- System-assigned managed identity
- RBAC role assignments
- Key Vault CSI via Dapr secrets component
- All 6 mandatory CAF tags with defaults
- Diagnostic settings comprehensive
- Container Registry with admin disabled

### ❌ Gaps
- No private endpoint on Container Registry or Container Apps Environment

---

## Cost Optimization

### ✅ Compliant
- Container Apps scale to zero (Consumption plan)
- CPU/memory allocations variable-driven per app
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert
- No autoscale trigger configuration documented (KEDA scalers)
- Scale-to-zero cold start latency not documented

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Container Apps Environment
- Log Analytics workspace with structured log queries
- Application Insights via Dapr telemetry
- All 6 CAF tags present
- README and ARCHITECTURE.md present

---

## Performance Efficiency

### ✅ Compliant
- Container Apps scale dynamically (KEDA-based)
- Dapr sidecar for service-to-service invocation (low overhead)
- Container Registry for fast local pulls
- CPU/memory configurable per app

### ❌ Gaps
- No KEDA scaler examples (HTTP, Service Bus, custom metrics)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No min replicas | Set `min_replicas = 1` on production-critical apps to eliminate cold start |
| Medium | No AZ on environment | Add `zone_redundancy_enabled = true` on Container Apps Environment |
| Medium | No private endpoint | Add private endpoint for Container Registry |
| Medium | No KEDA examples | Add KEDA HTTP/Service Bus scaler examples to README |
| Low | No health probes | Add `liveness_probe` and `readiness_probe` examples |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 77% / 91% | Initial assessment. No IaC changes — gaps in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
