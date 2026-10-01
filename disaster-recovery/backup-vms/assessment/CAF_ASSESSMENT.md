# CAF Assessment — Backup VMs

**Last assessed:** 2026-10-02
**Pattern:** `disaster-recovery/backup-vms/`
**Source:** https://learn.microsoft.com/en-us/azure/backup/backup-azure-vms-introduction

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ❌ 2/6 | ⚠️ Partial 4/6 |
| Security | ⚠️ Partial 2/6 | ✅ 5/6 |
| Cost Optimization | ⚠️ Partial 2/4 | ✅ 4/4 |
| Operational Excellence | ❌ 1/5 | ⚠️ Partial 4/5 |
| Performance Efficiency | ⚠️ Partial 2/4 | ✅ 3/4 |

**Sandbox score:** ~48% — broken reference + missing protected VM resource make this non-functional
**Production score (hardening applied):** ~79% — viable after critical fixes and protected VM enrollment

---

## Reliability

### ✅ Compliant
- `soft_delete_enabled` on vault — accidental/malicious deletions are recoverable for 14 days
- Daily, weekly, and monthly retention tiers — multiple recovery points for varied RPO requirements
- `SystemAssigned` managed identity — secure vault operations
- CAF tags applied — resource attribution and lifecycle management

### ❌ Gaps
- **Critical:** Diagnostic setting references `azurerm_recovery_services_vault.main` but vault resource is `.this` — **will fail `terraform plan`**. **Fix `.main` → `.this` immediately.**
- No `azurerm_backup_protected_vm` resource — backup policy is defined but never applied to any VM. **Add `azurerm_backup_protected_vm` with `for_each` enrollment over target VM IDs.**

---

## Security

### ✅ Compliant
- `soft_delete_enabled` — backup data protected against deletion for 14 days
- `SystemAssigned` MI — credential-free vault operations
- CAF tags with DataClassification support

### ❌ Gaps
- **Critical:** Broken diagnostic reference prevents security audit logging from functioning. **Fix `.main` → `.this`.**
- No private endpoint — backup traffic traverses public internet. **Add `azurerm_private_endpoint` for Recovery Services vault.**
- No immutability policy — vault data can be overwritten. **Evaluate `immutability_settings` for production.**

---

## Cost Optimization

### ✅ Compliant
- Tiered retention (daily/weekly/monthly) — tune counts to balance cost and recovery granularity
- Soft delete prevents accidental cost-generating re-protection cycles

### ❌ Gaps
- No budget alert — VM backup costs scale with disk size and count. **Add `azurerm_consumption_budget_resource_group`.**
- No `azurerm_backup_protected_vm` — vault is deployed but no VMs are enrolled, hiding true cost until enrollment. **Add protected VM resources to surface actual cost.**

---

## Operational Excellence

### ✅ Compliant
- `SystemAssigned` MI — secure operational identity
- Tiered retention policy — clearly expressed recovery SLA

### ❌ Gaps
- **Critical:** Broken diagnostic setting reference (`.main`) — vault events are not logged. **Fix `.main` → `.this` in diagnostic setting.**
- No `azurerm_backup_protected_vm` — the primary operational deliverable (VM protection) is absent. **Add `for_each` protected VM enrollment.**
- No backup failure alert. **Add `azurerm_monitor_metric_alert` for `BackupHealthEvent` metric.**
- No runbook for restore procedure documented. **Add restore steps to ARCHITECTURE.md.**

---

## Performance Efficiency

### ✅ Compliant
- Daily backup retention provides fast operational restore from recent snapshots
- `SystemAssigned` MI avoids authentication latency overhead

### ❌ Gaps
- No `instant_restore_retention_days` set — snapshot-based instant restore not configured. **Add instant restore tier for low-RTO operational restores.**
- No zone-redundant vault option evaluated. **Consider ZRS for low-RTO intra-region restores.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken diagnostic setting reference | Fix `azurerm_recovery_services_vault.main` → `.this` in diagnostic setting | [ ] |
| High | No protected VM resource | Add `azurerm_backup_protected_vm` with `for_each` enrollment over target VM IDs | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No private endpoint for vault | Add `azurerm_private_endpoint` for Recovery Services vault | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~48% / ~79% | Initial full 5-pillar assessment. Two critical bugs identified: broken diagnostic reference and missing protected VM resource. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The absence of `azurerm_backup_protected_vm` means this pattern deploys a vault with a policy but protects no VMs — it is functionally incomplete. This is likely the most impactful single fix.
- The `.main` → `.this` reference bug is identical to the one in `backup-vault` — these patterns share a common origin and the same fix applies.
- Soft delete is enabled but should be paired with immutability for production ransomware scenarios — soft delete can be disabled by a compromised admin; immutability cannot.
