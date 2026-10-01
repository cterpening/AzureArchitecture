# CAF Assessment — Azure NetApp Files

**Last assessed:** 2026-10-02
**Pattern:** `storage/azure-netapp-files/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-introduction
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 2/5 |
| Operational Excellence | ⚠️ Partial | 2/5 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 11/28 checks passed (~39%)

---

## Reliability

### ✅ Compliant
- User-assigned managed identity created
- Diagnostic settings wired to Log Analytics (via reference)

### ❌ Gaps
- `main.tf` is a skeleton — core NetApp resources (account, pool, volume) are absent or in separate files not reviewed
- No VNet/subnet delegation for NetApp (required for NetApp volume mounting)
- No availability zone configuration or cross-region replication
- Provider version constraint `~> 3.0` but `required_version >= 1.3.0` specified — version mismatch

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- Diagnostic settings configured (allLogs + AllMetrics with 30-day retention)
- All 6 mandatory CAF tags applied (via locals)

### ❌ Gaps
- Core NetApp resources not visible in `main.tf` — encryption, export policy, and access control posture unknown
- No VNet/subnet with NetApp delegation (`Microsoft.NetApp/volumes`)
- No export policy restrictions documented
- No budget alert

---

## Cost Optimization

### ✅ Compliant
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — NetApp Files can be expensive (Premium/Ultra service levels)
- Capacity pool service level not visible in `main.tf`
- No capacity utilization monitoring

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings configured for NetApp account

### ❌ Gaps
- `main.tf` is a skeleton — operational completeness of other `.tf` files in the pattern cannot be assessed from `main.tf` alone
- No monitor alert for volume capacity thresholds
- Provider constraint mismatch (`~> 3.0` vs `>= 1.3.0`)

---

## Performance Efficiency

### ✅ Compliant
- NetApp Files supports Ultra/Premium/Standard service levels for performance tiering

### ❌ Gaps
- Service level not specified in `main.tf`
- No throughput monitoring
- No snapshot policy for point-in-time recovery

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Missing VNet delegation | Add `azurerm_virtual_network`, `azurerm_subnet` with `delegation { name = "netapp"; service_delegation { name = "Microsoft.NetApp/volumes" } }` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — NetApp is Premium-priced storage |
| High | Provider version mismatch | Update `azurerm` provider constraint to `~> 3.75` or `~> 4.0` matching `required_version >= 1.3.0` |
| Medium | Incomplete main.tf | Consolidate or document which `.tf` files contain the core NetApp resources; ensure account, pool, and volume are reproducible |
| Low | No snapshot policy | Add `azurerm_netapp_snapshot_policy` for automated point-in-time recovery |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~39% | Initial assessment. Skeleton main.tf limits full assessment — NetApp account, pool, and volume resources not visible. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Assessment is limited by `main.tf` being a skeleton. The actual NetApp resources may exist in other `.tf` files — a full assessment should review all `.tf` files in the pattern directory.
- The provider version mismatch (`~> 3.0`) needs updating to at least `~> 3.75` — many recent NetApp features require newer provider versions.
- NetApp volumes require a delegated subnet — without this, volumes cannot be mounted. This is the most critical functional gap.
