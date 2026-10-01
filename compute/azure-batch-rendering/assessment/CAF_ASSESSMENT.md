# CAF Assessment — Azure Batch Rendering

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-batch-rendering/`
**Source:** https://learn.microsoft.com/en-us/azure/batch/batch-rendering-service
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
- Tiered pools: dedicated (guaranteed) + spot/low-priority (cost-optimized)
- Key Vault with purge protection enabled
- Diagnostic settings on Batch Account to Log Analytics
- Storage TLS 1.2 enforced

### ❌ Gaps
- Storage authentication uses `StorageKeys` (not managed identity)
- No VNet subnet injection for pool VMs (public compute nodes)
- No private endpoint for Batch Account or storage

---

## Security

### ✅ Compliant
- System-assigned managed identity on Storage and Batch Account
- Key Vault with purge protection and RBAC-appropriate configuration
- Separate storage containers for job data isolation
- All 6 mandatory CAF tags present

### ❌ Gaps
- Storage authentication uses `StorageKeys` — managed identity preferred
- No VNet subnet injection for batch pool nodes
- No private endpoint for Batch Account or storage
- No NSG on batch pool subnet

---

## Cost Optimization

### ✅ Compliant
- Spot/low-priority pool for rendering jobs (up to 80% cost reduction)
- Configurable pool sizing (dedicated + spot counts)
- Standard LRS storage (appropriate for transient render assets)
- Key Vault purge protection avoids accidental deletion costs

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Tiered pool strategy as code (dedicated + spot clearly separated)
- Diagnostic settings on Batch Account
- Start task bootstrap for software installation
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for pool node failures or job failures

---

## Performance Efficiency

### ✅ Compliant
- Spot nodes maximize throughput per dollar for rendering
- Configurable VM sizes for render workloads
- Pool auto-scaling formula capability available (configurable)
- Separate storage containers for input/output isolation

### ❌ Gaps
- No autoscale formula on either pool
- No parallel task slots configuration per node

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Storage key auth | Change `storage_account_authentication_mode = "BatchAccountManagedIdentity"` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No VNet injection | Add VNet + subnet + `network_configuration { subnet_id = ... }` to both batch pools |
| Low | No autoscale | Add auto-scale formula to spot pool for dynamic node count based on queue depth |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~70% | Initial assessment. Tiered pool and cost optimization are strong; storage auth mode and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
