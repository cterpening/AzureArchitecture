# CAF Assessment — Managed Disks ZRS

**Last assessed:** 2026-10-02
**Pattern:** `storage/managed-disks-zrs/`
**Source:** https://learn.microsoft.com/en-us/azure/virtual-machines/disks-redundancy
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 2/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 2/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 12/29 checks passed (~41%)

---

## Reliability

### ✅ Compliant
- Premium_ZRS SKU for both OS and data disks (zone-resilient by storage tier)
- Separate OS (128 GiB) and data (512 GiB) disks provisioned

### ❌ Gaps
- Diagnostic settings reference `azurerm_managed_disk.main` — resource does not exist (declared as `.zrs_os` and `.zrs_data`) — **deployment blocker**
- `zone = null` on both disks defeats zone pinning intent — disks are ZRS but not pinned to a zone for VM colocality
- No VM resource — disks are unattached and non-functional
- User-assigned identity created but not attached to any resource

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- UAI created but not attached to any resource (`identity` block absent from disk resources)
- No Disk Encryption Set or CMK configured
- No VM resource to host the disks — security posture of hosting compute unknown

---

## Cost Optimization

### ✅ Compliant
- Premium_ZRS disks — appropriate for ZRS redundancy requirement
- Right-sized: 128 GiB OS + 512 GiB data
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No VM resource — total compute+storage cost unknown

---

## Operational Excellence

### ✅ Compliant
- Both disk types (OS and data) provisioned as code
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings (`.main` → `.zrs_os`/`.zrs_data`) — deployment blocker
- UAI not attached to any resource
- No VM resource — disk attachment not defined
- No monitor alert for disk throttling or burst credit depletion

---

## Performance Efficiency

### ✅ Compliant
- Premium_ZRS: consistent sub-millisecond latency + zone redundancy
- Separate OS and data disks for I/O isolation

### ❌ Gaps
- `zone = null` — no zone pinning for VM colocality (cross-zone disk access adds latency)
- No VM to attach disks to — performance profile not exercised
- No disk bursting configuration

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Fix `azurerm_monitor_diagnostic_setting` to reference `azurerm_managed_disk.zrs_os.id` and `azurerm_managed_disk.zrs_data.id` separately (or pick one as representative) |
| High | Disks unattached | Add `azurerm_linux_virtual_machine` or `azurerm_windows_virtual_machine` that attaches both disks |
| High | Zone not pinned | Set `zone = 1` (or a variable) on both disk resources for VM colocality |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | UAI not wired | Attach UAI to the VM resource once added: `identity { type = "UserAssigned"; identity_ids = [...] }` |
| Low | No CMK | Add `azurerm_disk_encryption_set` with a Key Vault key for customer-managed encryption |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~41% | Initial assessment. Pattern is functionally incomplete — unattached disks with a broken diagnostic ref. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern demonstrates the ZRS disk SKU correctly but is functionally incomplete without a VM to attach the disks to.
- `zone = null` is inconsistent with a ZRS-focused pattern — setting a zone ensures the VM and disks are co-located in the same AZ, which is required for best performance.
- The `.main` diagnostic reference bug is the same issue seen across most storage patterns.
