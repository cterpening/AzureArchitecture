# CAF Assessment — AKS Microservices with Istio Service Mesh

**Last assessed:** 2026-09-29
**Pattern:** `compute/aks-microservices-service-mesh/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 5/8 |
| Security | ✅ Compliant | 7/8 |
| Cost Optimization | ⚠️ Partial | 4/7 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 26/36 checks passed (~72%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on AKS cluster
- RBAC role assignments configured
- Diagnostic settings on cluster and node pools
- NSGs on subnets
- Multiple node pools configured

### ❌ Gaps
- No availability zones on node pools (`zones` argument not set)
- No cluster autoscaler / min_count/max_count on node pools
- No pod disruption budgets defined in IaC
- No multi-region failover path

---

## Security

### ✅ Compliant
- System-assigned managed identity (kubelet identity)
- RBAC enabled on cluster
- Azure CNI networking with network policies
- Key Vault CSI driver integration
- Diagnostic settings present
- All 6 mandatory CAF tags with defaults
- Container Registry with admin disabled

### ❌ Gaps
- No private cluster configuration (`private_cluster_enabled`)

---

## Cost Optimization

### ✅ Compliant
- Node pool VM sizes variable-driven
- Standard load balancer (not Basic)
- Log Analytics retention configurable
- Container Registry SKU configurable

### ❌ Gaps
- No spot node pool for non-critical workloads
- No cluster autoscaler (fixed node count)
- No budget alert

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on AKS, ACR, Key Vault
- Log Analytics workspace + Container Insights
- All 6 CAF tags present
- README and ARCHITECTURE.md present
- RBAC for cluster operations

### ❌ Gaps
- No alert rules for node NotReady or pod crash-loop conditions

---

## Performance Efficiency

### ✅ Compliant
- Azure CNI for pod networking (better performance than kubenet)
- Multiple node pools (system + user separation)
- Container Registry in same region

### ❌ Gaps
- No horizontal pod autoscaler examples
- No node autoscaler configuration
- Istio sidecar resource overhead not documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No AZ on node pools | Add `zones = ["1","2","3"]` to each node pool block |
| High | No autoscaler | Add `auto_scaling_enabled = true`, `min_count`, `max_count` to node pools |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No private cluster | Add `private_cluster_enabled = var.enable_private_cluster` variable |
| Medium | No node health alerts | Add `azurerm_monitor_metric_alert` for node NotReady |
| Low | No spot pool | Document spot node pool pattern for non-critical Istio workloads |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~72% | Initial assessment. No IaC changes — gaps documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
