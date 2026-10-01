# CAF Assessment — NetApp Cross-Region Replication

**Last assessed:** 2026-10-02
**Pattern:** `storage/netapp-cross-region/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-introduction
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/7 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 2/5 |
| Operational Excellence | ⚠️ Partial | 2/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 13/30 checks passed (~43%)

---

## Reliability

### ✅ Compliant
- Dual-region resource groups (primary + secondary) scoped correctly
- Premium service level on both capacity pools (4 TiB each)
- Symmetric pool sizing across regions

### ❌ Gaps
- Multiple resource reference mismatches: UAI and diagnostic settings reference `.main` which is not declared (declared as `.primary`/`.secondary`) — **deployment blocker**
- No `azurerm_netapp_volume` resources — data tier not provisioned
- No `azurerm_netapp_volume_replication` resource — cross-region replication not configured despite being the pattern's purpose
- No VNet/subnet delegation for NetApp in either region

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- All 6 mandatory CAF tags present
- Diagnostic settings targeting primary NetApp account

### ❌ Gaps
- Multiple resource reference mismatches — deployment blockers
- No VNet/subnet with NetApp delegation in either region
- NetApp volumes not created — export policy and access controls not defined
- No replication relationship — secondary region is not protected

---

## Cost Optimization

### ✅ Compliant
- Premium service level on both pools (appropriate for cross-region DR scenario)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — dual-region Premium NetApp is expensive
- Cross-region replication peering charges not accounted for
- No volume size limits defined

---

## Operational Excellence

### ✅ Compliant
- Dual-region RG structure establishes correct DR topology
- All 6 CAF tags present

### ❌ Gaps
- Multiple reference mismatches (`.main` vs `.primary`/`.secondary`) — deployment blockers
- No volumes, no replication — pattern's core purpose not implemented
- No monitoring for replication lag or unhealthy replication status
- UAI uses wrong resource group reference (`.main` instead of `.primary`)

---

## Performance Efficiency

### ✅ Compliant
- Premium service level provides consistent throughput in both regions
- Symmetric 4 TiB pool sizing avoids replication bottlenecks

### ❌ Gaps
- No volumes to measure throughput against
- No replication schedule or RPO/RTO configuration
- No snapshot policy for point-in-time recovery

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Reference mismatches | Fix all `.main` references: `azurerm_resource_group.main` → `.primary`, `azurerm_netapp_account.main` → `.primary` in UAI and diagnostic setting blocks |
| High | No volumes | Add `azurerm_netapp_volume` in both primary and secondary regions with proper subnet delegation |
| High | No cross-region replication | Add `azurerm_netapp_volume_replication` resource linking primary and secondary volumes |
| High | No VNet delegation | Add `azurerm_virtual_network` + `azurerm_subnet` with `delegation { name = "netapp" }` in both regions |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — dual-region Premium NetApp is highest-cost storage pattern in repo |
| Medium | No replication monitoring | Add `azurerm_monitor_metric_alert` for replication lag and unhealthy replication |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~43% | Initial assessment. Pattern's core purpose (cross-region replication) is not implemented. Multiple reference bugs prevent deployment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is functionally incomplete — without volumes and `azurerm_netapp_volume_replication`, there is no cross-region replication at all.
- Fix the `.main` → `.primary` reference mismatches first, then add volumes and the replication resource.
- Dual-region Premium NetApp (4 TiB × 2 pools) is likely the highest-cost pattern in the repo — budget alerts are critical.
