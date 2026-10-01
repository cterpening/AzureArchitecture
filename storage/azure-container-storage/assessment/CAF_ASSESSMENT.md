# CAF Assessment — Azure Container Storage

**Last assessed:** 2026-10-02
**Pattern:** `storage/azure-container-storage/`
**Source:** https://learn.microsoft.com/en-us/azure/storage/container-storage/container-storage-introduction
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 15/29 checks passed (~52%)

---

## Reliability

### ✅ Compliant
- AKS with system-assigned managed identity
- Container Storage extension auto-upgrade enabled (stable release train)
- Log Analytics workspace deployed

### ❌ Gaps
- Diagnostic settings reference `azurerm_kubernetes_cluster.main` but resource is declared as `.this` — **deployment blocker**
- AKS has no VNet or private cluster configuration
- No node pool autoscaling configured

---

## Security

### ✅ Compliant
- System-assigned managed identity on AKS cluster
- All 6 mandatory CAF tags present (including DataClassification)

### ❌ Gaps
- Resource reference mismatch in diagnostic settings (`.main` vs `.this`) — deployment blocker
- AKS has no VNet injection or private cluster
- No network policy on AKS cluster (no pod-level network controls)
- No node OS disk encryption configured
- No NSG on AKS node subnet

---

## Cost Optimization

### ✅ Compliant
- Standard node VM size (variable-driven)
- Log Analytics on PerGB2018
- Container Storage extension auto-upgrade avoids manual maintenance costs

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No node pool autoscale — cluster cannot right-size for demand

---

## Operational Excellence

### ✅ Compliant
- Container Storage extension with auto-upgrade enabled
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — highest-priority fix
- ARM template deployment for extension is brittle — state management risk
- No monitor alert rules for storage pool capacity or AKS node health

---

## Performance Efficiency

### ✅ Compliant
- Azure Container Storage supports ephemeral disk, Azure Disk, and Azure Elastic SAN backends
- Dedicated node pool for storage I/O-intensive workloads (via node pool extension)

### ❌ Gaps
- No autoscale on node pool — performance cannot adapt to I/O demand
- No storage pool type specified (ephemeral/disk/SAN) — backend unspecified

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_kubernetes_cluster.main.id` → `azurerm_kubernetes_cluster.this.id` in `azurerm_monitor_diagnostic_setting` |
| High | No VNet/private cluster | Add `azurerm_virtual_network`, `azurerm_subnet`, `default_node_pool.vnet_subnet_id`, and `private_cluster_enabled = true` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network policy | Add `network_profile { network_policy = "azure" }` to AKS cluster |
| Medium | No autoscale | Add `enable_auto_scaling = true` with `min_count`/`max_count` on node pool |
| Low | Node OS encryption | Add `os_disk_type = "Managed"` + disk encryption set reference |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% | Initial assessment. Resource reference bug is deployment blocker; AKS hardening is primary security gap. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `.main` vs `.this` resource reference mismatch is the same issue as in `storage/azure-backup-blobs` and other storage patterns — fix as a batch across the storage category.
- Azure Container Storage is still in GA phase — the ARM template extension deployment is the current recommended approach; this creates Terraform state drift risk.
