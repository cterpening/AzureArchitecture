# CAF Assessment — Service Fabric Managed Cluster

**Last assessed:** 2026-10-02
**Pattern:** `compute/service-fabric-managed/`
**Source:** https://learn.microsoft.com/en-us/azure/service-fabric/overview-managed-clusters
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 16/28 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- Azure Service Fabric Managed Cluster abstraction (reduces operational overhead vs classic)
- User-assigned managed identity
- Diagnostic settings to Log Analytics

### ❌ Gaps
- Default administrator password defined in variables — plain text credential risk
- Static node count (5) — no autoscaling
- No private cluster endpoints

---

## Security

### ✅ Compliant
- User-assigned managed identity
- Managed Cluster abstraction handles underlying VMSS/ILB security
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- Plain admin password in variables — must use Key Vault or certificate-based auth
- No private link cluster endpoints
- No NSG customization on node type subnets
- UAI RBAC role assignments absent

---

## Cost Optimization

### ✅ Compliant
- Managed Cluster reduces operational cost vs classic clusters
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Static node count (5) — no scale-to-match-demand

---

## Operational Excellence

### ✅ Compliant
- Managed Cluster abstraction provides automatic upgrades
- Diagnostic settings on Managed Cluster
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for cluster health or node failures

---

## Performance Efficiency

### ✅ Compliant
- Managed Cluster with configurable VM SKU
- Silver reliability tier provides 5-node SLA

### ❌ Gaps
- No autoscale on node type
- No secondary node types for specialized workloads

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Plain admin password | Replace with certificate-based cluster authentication or Key Vault–referenced secret |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No private endpoints | Add private endpoint configuration to managed cluster for API server access |
| Medium | No autoscale | Configure `azurerm_service_fabric_managed_node_type` with `auto_scale_policies` |
| Low | UAI RBAC absent | Add `azurerm_role_assignment` for UAI to relevant resources |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. Managed Cluster abstraction is correct choice; plain admin password and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Service Fabric Managed Clusters significantly reduce operational overhead vs classic clusters — this is the recommended approach for new deployments.
- Certificate-based cluster authentication is the Service Fabric recommended approach — replace the admin password variable.
