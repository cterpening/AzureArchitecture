# CAF Assessment — Azure HPC Cache

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-hpc-cache/`
**Source:** https://learn.microsoft.com/en-us/azure/hpc-cache/hpc-cache-overview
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
- Dedicated `/24` subnet compliant with HPC Cache sizing requirements
- User-assigned managed identity
- Diagnostic settings to Log Analytics

### ❌ Gaps
- No storage targets defined — cache has nothing to front
- No availability zone configuration
- No NSG on HPC Cache subnet

---

## Security

### ✅ Compliant
- User-assigned managed identity
- Dedicated VNet/subnet for HPC Cache
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- UAI not wired to HPC Cache resource
- No NSG on HPC Cache subnet
- No storage targets — backend storage security posture unknown
- No access policy (NFS export rules) configured

---

## Cost Optimization

### ✅ Compliant
- HPC Cache SKU and cache size variable-driven
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — HPC Cache has significant hourly cost
- Cache capacity not tuned — may be over-provisioned

---

## Operational Excellence

### ✅ Compliant
- Dedicated subnet sizing documented in code (`/24`)
- Diagnostic settings configured
- All 6 CAF tags present

### ❌ Gaps
- No storage targets — cache non-functional without them
- No monitor alert for cache utilization or hit ratio

---

## Performance Efficiency

### ✅ Compliant
- Dedicated `/24` subnet for high-throughput NFS traffic
- HPC Cache provides NFS/SMB caching layer reducing backend storage latency

### ❌ Gaps
- No storage targets — no data to cache
- No throughput monitoring
- Cache size not specified as a variable

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No storage targets | Add `azurerm_hpc_cache_blob_target` or `azurerm_hpc_cache_nfs_target` pointing to backend storage |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — HPC Cache has significant hourly cost |
| Medium | No NSG | Add `azurerm_network_security_group` with NFS ports (2049, 4045, 4046, 4047 TCP/UDP) and `azurerm_subnet_network_security_group_association` |
| Medium | UAI not wired | Add `identity { type = "UserAssigned" }` block to HPC Cache resource |
| Low | No cache alert | Add `azurerm_monitor_metric_alert` for cache utilization % |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. HPC Cache resource correctly sized; storage targets and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
