# CAF Assessment — AKS Dapr Microservices

**Last assessed:** 2026-10-02
**Pattern:** `compute/aks-dapr-microservices/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dapr/
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 6/7 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 4/6 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ✅ Compliant | 6/7 |

**Overall:** ⚠️ Partial — 27/35 checks passed (~77%)

---

## Reliability

### ✅ Compliant
- AKS node pool autoscaling with availability zones (`zones = ["1","2","3"]`)
- Fully passwordless RBAC integration (Cosmos DB, Service Bus, ACR, Key Vault)
- Key Vault CSI driver enabled on AKS
- Diagnostic settings on AKS cluster to Log Analytics
- Log Analytics workspace always deployed

### ❌ Gaps
- No private endpoints for Cosmos DB, Service Bus, Key Vault, or ACR

---

## Security

### ✅ Compliant
- System-assigned managed identity on AKS with kubelet RBAC bindings
- RBAC role assignments for all backend services (no shared keys)
- Key Vault CSI driver for in-cluster secret injection
- AKS availability zones configured
- All 6 mandatory CAF tags present

### ❌ Gaps
- No private endpoints for Cosmos DB, Service Bus, Key Vault, or ACR
- AKS API server not private (`private_cluster_enabled` not set)
- No network policy on AKS cluster (`network_policy` not configured)
- No NSG on AKS node subnet

---

## Cost Optimization

### ✅ Compliant
- AKS autoscaler enables right-sizing
- System node pool separated from workload nodes (allows scale-to-zero on workload pool)
- Log Analytics on PerGB2018
- Standard SKU on Service Bus and Cosmos DB

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No spot node pool for non-critical Dapr sidecar workloads

---

## Operational Excellence

### ✅ Compliant
- Dapr component registered as code (reproducible)
- AKS diagnostic settings including kube-apiserver, controller-manager, scheduler
- RBAC assignments explicitly defined
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for Dapr component failures or AKS node health

---

## Performance Efficiency

### ✅ Compliant
- Multi-AZ AKS node pools for HA and load distribution
- Cosmos DB with serverless or provisioned throughput variable-driven
- Service Bus Standard for reliable async message routing
- Key Vault CSI avoids runtime secret fetch latency

### ❌ Gaps
- No HPA (Horizontal Pod Autoscaler) configuration for Dapr microservice pods

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No private endpoints | Add private endpoints for Cosmos DB, Service Bus, Key Vault, and ACR |
| Medium | AKS API server public | Add `private_cluster_enabled = true` to AKS cluster |
| Medium | No network policy | Add `network_profile { network_policy = "azure" }` to AKS |
| Low | No HPA | Add HPA manifests or reference autoscale configuration in ARCHITECTURE.md |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~77% | Initial assessment. Strongest compute pattern in this group — passwordless RBAC and multi-AZ are excellent. Private endpoints and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The passwordless RBAC integration across Cosmos DB (built-in role), Service Bus, ACR, and Key Vault is a reference implementation for other AKS patterns.
- Multi-AZ node pools (`zones = ["1","2","3"]`) is best practice — should be added to all AKS patterns in the repo.
