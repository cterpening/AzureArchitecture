# CAF Assessment — Azure CycleCloud

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-cyclecloud/`
**Source:** https://learn.microsoft.com/en-us/azure/cyclecloud/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 15/28 checks passed (~54%)

---

## Reliability

### ✅ Compliant
- Dedicated segmented subnets for CycleCloud controller vs HPC compute nodes
- User-assigned managed identity
- TLS 1.2 on storage account

### ❌ Gaps
- CycleCloud VM itself and NSGs not declared in Terraform
- No availability zone configuration
- No private endpoint for storage account

---

## Security

### ✅ Compliant
- Separate subnets for CycleCloud controller and compute (network segmentation)
- User-assigned managed identity
- Storage TLS 1.2 enforced
- All 6 mandatory CAF tags present

### ❌ Gaps
- CycleCloud VM not in Terraform — VM security posture (NSG, disk encryption, OS patching) unknown
- No NSG defined for either subnet
- No private endpoint for storage
- UAI RBAC role assignments absent

---

## Cost Optimization

### ✅ Compliant
- CycleCloud orchestrates Spot/low-priority HPC nodes for cost reduction
- Standard LRS storage (appropriate for scheduler state)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — HPC workloads can incur significant burst costs
- CycleCloud VM not defined — VM SKU cost unknown

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on storage account to Log Analytics
- Subnet segmentation documented in code
- All 6 CAF tags present

### ❌ Gaps
- CycleCloud VM and NSGs absent — operational completeness unknown
- No monitor alert for HPC job failures

---

## Performance Efficiency

### ✅ Compliant
- CycleCloud enables on-demand HPC cluster auto-scaling (post-deployment via CycleCloud portal)
- Separate subnet for compute nodes enables high-bandwidth intra-cluster networking

### ❌ Gaps
- VM placement proximity group not configured for low-latency MPI workloads
- No InfiniBand subnet or accelerated networking configuration

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | CycleCloud VM absent | Add `azurerm_linux_virtual_machine` for CycleCloud server with UAI and data disk |
| High | No NSGs | Add `azurerm_network_security_group` for both CycleCloud and compute subnets |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — HPC burst workloads are expensive |
| Medium | UAI RBAC absent | Add `azurerm_role_assignment` for UAI (Contributor on subscription or specific resource group) |
| Low | No proximity group | Add `azurerm_proximity_placement_group` for low-latency MPI workloads |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~54% | Initial assessment. Network segmentation is good; CycleCloud VM and NSGs are the critical missing pieces. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
