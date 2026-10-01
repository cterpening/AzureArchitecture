# CAF Assessment — AKS KEDA Autoscaling

**Last assessed:** 2026-10-02
**Pattern:** `compute/aks-keda-autoscaling/`
**Source:** https://learn.microsoft.com/en-us/azure/aks/keda-about
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/7 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ✅ Compliant | 5/6 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ✅ Compliant | 6/7 |

**Overall:** ⚠️ Partial — 27/35 checks passed (~77%)

---

## Reliability

### ✅ Compliant
- AKS system + dedicated workload node pools with scale-to-zero (KEDA)
- Built-in KEDA add-on profile enabled
- Granular diagnostic logging across compute and trigger sources
- Log Analytics workspace always deployed

### ❌ Gaps
- No private endpoints on Storage, Service Bus, or Key Vault
- No availability zone configuration on node pools

---

## Security

### ✅ Compliant
- System-assigned managed identity on AKS with RBAC bindings (Storage, Service Bus, Key Vault)
- All 6 mandatory CAF tags present
- Key Vault for secrets management
- Diagnostic settings on AKS and Service Bus

### ❌ Gaps
- No private endpoints for Storage, Service Bus, or Key Vault
- No network policy on AKS cluster
- No private cluster configuration
- No NSG on AKS node subnet

---

## Cost Optimization

### ✅ Compliant
- Dedicated workload node pool with scale-to-zero capability (KEDA-driven)
- System node pool isolated from workload scaling events
- Service Bus Standard SKU
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- KEDA add-on profile enables event-driven autoscaling without sidecar overhead
- Diagnostic logging across AKS kube-apiserver, controller, scheduler, and Service Bus
- RBAC role assignments explicitly in code
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for KEDA scaler failures or queue depth breaches

---

## Performance Efficiency

### ✅ Compliant
- Scale-to-zero workload node pool (maximum cost efficiency)
- KEDA built-in add-on for event-driven scaling response
- Service Bus queue as KEDA trigger source
- Dedicated workload node pool prevents resource contention

### ❌ Gaps
- No availability zones on node pools — single-AZ failure impacts all workload pods

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No private endpoints | Add private endpoints for Storage, Service Bus, and Key Vault |
| Medium | No AZ on node pools | Add `zones = ["1","2","3"]` to system and workload node pool configurations |
| Medium | No network policy | Add `network_profile { network_policy = "azure" }` to AKS cluster |
| Low | No KEDA alert | Add `azurerm_monitor_metric_alert` for Service Bus message count threshold |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~77% | Initial assessment. Excellent KEDA + scale-to-zero implementation; private endpoints and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Scale-to-zero on a dedicated workload node pool with KEDA is one of the best cost optimization patterns in the repo — the combination of AKS autoscaler + KEDA is the recommended approach for event-driven workloads.
