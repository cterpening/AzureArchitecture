# CAF Assessment — Azure File Sync

**Last assessed:** 2026-10-02
**Pattern:** `storage/azure-file-sync/`
**Source:** https://learn.microsoft.com/en-us/azure/storage/file-sync/file-sync-introduction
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
- Full File Sync topology (sync service, sync group, cloud endpoint) deployed
- TLS 1.2 enforced on storage account
- System-assigned managed identity on storage account
- Log Analytics workspace deployed

### ❌ Gaps
- Diagnostic settings reference `azurerm_storage_sync.main` but resource is declared as `.this` — **deployment blocker**
- LRS redundancy only — no ZRS/GRS for hybrid file sync scenario
- No server endpoint defined (only cloud endpoint) — on-premises sync incomplete

---

## Security

### ✅ Compliant
- System-assigned managed identity on storage account
- TLS 1.2 enforced
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- No private endpoint on storage account or File Sync service
- No network_rules on storage account (public access open)
- No server endpoint resource defined — hybrid connectivity not secured

---

## Cost Optimization

### ✅ Compliant
- Standard LRS (cost-appropriate for sandbox file sync)
- File share sized at 50 GiB (right-sized)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No cloud tiering policy to reduce hot storage costs for infrequently accessed files

---

## Operational Excellence

### ✅ Compliant
- Full sync topology (sync service, group, cloud endpoint) as code
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch — highest-priority fix
- No server endpoint defined — on-prem side of sync not provisioned
- No monitor alert for sync errors or session health

---

## Performance Efficiency

### ✅ Compliant
- Azure File Sync cloud tiering capability (when server endpoint configured)
- TLS 1.2 for secure file transfer performance

### ❌ Gaps
- No server endpoint — cloud tiering not activated
- No cloud tiering policy (heat threshold / volume free space)
- LRS only — no zone-redundant performance for multi-AZ workloads

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_storage_sync.main` → `azurerm_storage_sync.this` in `azurerm_monitor_diagnostic_setting` |
| High | No server endpoint | Add `azurerm_storage_sync_server_endpoint` resource with cloud tiering policy |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network isolation | Add `network_rules { default_action = "Deny" }` on storage account; add private endpoint for File Sync service endpoint |
| Low | Upgrade redundancy | Change `account_replication_type` to `"ZRS"` or `"GRS"` for production file sync data |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% | Initial assessment. Resource ref bug is deployment blocker; server endpoint omission means hybrid sync is not operational. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- File Sync is a hybrid pattern — without a server endpoint, the sync group has a cloud endpoint but no on-premises agent to sync with. The pattern is functionally incomplete without this resource.
- The `.main` vs `.this` resource reference issue is systemic across the storage group.
