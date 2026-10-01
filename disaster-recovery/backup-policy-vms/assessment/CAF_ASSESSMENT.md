# CAF Assessment — Backup Policy for VMs

**Last assessed:** 2026-10-02
**Pattern:** `disaster-recovery/backup-policy-vms/`
**Source:** https://learn.microsoft.com/en-us/azure/backup/backup-azure-vms-introduction

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 5/6 | ✅ 6/6 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~72% — well-structured backup policy pattern, private endpoint and alerting gaps
**Production score (hardening applied):** ~90% — near-full compliance with private endpoint + backup failure alert

---

## Reliability

### ✅ Compliant
- `cross_region_restore_enabled` on vault — enables restore in secondary region during primary outage
- Tiered retention (daily/weekly/monthly) with configurable counts — meets diverse RPO/RTO SLAs
- `for_each` enrollment for bulk VM assignment — all target VMs consistently protected
- Diagnostic settings enabled — vault operational events captured for alerting

### ❌ Gaps
- `vm_ids` defaults to empty list — no VMs are backed up by default. **Provide a populated example `vm_ids` list in `variables.tf` or require the variable (no default).** Deployers may miss that the vault is empty.

---

## Security

### ✅ Compliant
- Full variable block with input validation — prevents misconfiguration at plan time
- Diagnostic settings routing vault events to Log Analytics
- `cross_region_restore_enabled` uses GeoRedundant storage — data replicated securely
- `for_each` pattern enforces consistent policy application across all enrolled VMs

### ❌ Gaps
- No private endpoint on vault — backup traffic traverses public internet. **Add `azurerm_private_endpoint` for Recovery Services vault.**
- No backup failure alert — silent failures leave VMs unprotected without notification. **Add `azurerm_monitor_metric_alert` for backup job failure count (`BackupHealthEvent`).**

---

## Cost Optimization

### ✅ Compliant
- Tiered retention with configurable counts — tune retention to cost requirements
- `for_each` bulk enrollment avoids per-VM manual cost overhead
- Log Analytics on `PerGB2018` pricing tier

### ❌ Gaps
- No budget alert — unexpected VM enrollment growth drives vault costs up silently. **Add `azurerm_consumption_budget_resource_group`.**
- No retention right-sizing guidance. **Document recommended retention tier counts for dev/staging/prod environments.**

---

## Operational Excellence

### ✅ Compliant
- `for_each` enrollment pattern — scalable, idempotent VM protection
- Full variable block with input validation — safe operator experience
- Diagnostic settings on vault — operational log capture
- Tiered retention policy clearly expressed in Terraform

### ❌ Gaps
- No backup failure alert — operators are not notified when backup jobs fail. **Add `azurerm_monitor_metric_alert` targeting `BackupHealthEvent` metric on the vault.**
- `vm_ids` empty default means a `terraform apply` with defaults produces a vault with no protected VMs — silent misconfiguration. **Add a variable validation or README warning.**

---

## Performance Efficiency

### ✅ Compliant
- `cross_region_restore_enabled` — cross-region restore avoids single-region restore bottleneck
- Tiered retention — daily snapshots provide fast local restore; LRS for recent, GRS for DR
- Bulk `for_each` enrollment scales to large VM estates without Terraform sprawl

### ❌ Gaps
- No instant restore tier configuration. **Consider `instant_restore_retention_days` to accelerate operational restores.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| High | No backup failure alert | Add `azurerm_monitor_metric_alert` for `BackupHealthEvent` metric on vault | [ ] |
| Medium | No private endpoint on vault | Add `azurerm_private_endpoint` for Recovery Services vault | [ ] |
| Low | Empty `vm_ids` default | Provide example `vm_ids` list in `variables.tf` to demonstrate enrollment pattern | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~72% / ~90% | Initial full 5-pillar assessment. Identified budget alert, backup failure alerting, private endpoint, and vm_ids default gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `vm_ids = []` default is the most operationally dangerous gap — a deployed vault with no enrolled VMs gives a false sense of protection. Either require the variable or add a `precondition` that checks `length(var.vm_ids) > 0`.
- Backup failure alerts (`BackupHealthEvent`) are distinct from infrastructure alerts — they must be configured on the vault resource, not the VM or resource group.
- Private endpoint for Recovery Services vault requires a dedicated subnet and private DNS zone (`privatelink.{region}.backup.windowsazure.com`).
