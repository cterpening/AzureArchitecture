# CAF Assessment — Azure Backup for Blobs

**Last assessed:** 2026-10-02
**Pattern:** `storage/azure-backup-blobs/`
**Source:** https://learn.microsoft.com/en-us/azure/backup/blob-backup-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 17/30 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- `azurerm_data_protection_backup_vault` with system-assigned managed identity
- `azurerm_data_protection_backup_policy_blob_storage` with 30-day operational tier retention
- Blob versioning + change feed enabled on storage account
- TLS 1.2 enforced on storage account

### ❌ Gaps
- Diagnostic settings reference `azurerm_storage_account.main` but the resource is declared as `.this` — **this would fail `terraform plan`**; must be fixed before deployment
- LRS redundancy only — no GRS/ZRS for backup vault or storage; backup data itself is not geo-redundant
- No private endpoint on storage account — backup data accessible publicly
- No network_rules on storage account (public access open by default)

---

## Security

### ✅ Compliant
- System-assigned managed identity on backup vault
- Blob versioning and change feed for data protection
- TLS 1.2 enforced
- `DataClassification = "Confidential"` tag applied
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings (`.main` vs `.this`) — will break deployment
- No private endpoint on storage account
- No network_rules (public access open)
- No Key Vault CMK for encryption at rest

---

## Cost Optimization

### ✅ Compliant
- Operational tier retention (30 days) — appropriate for blob backup
- Standard LRS (cost-appropriate for sandbox)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No lifecycle management for backup vault vault-tier archival

---

## Operational Excellence

### ✅ Compliant
- Backup policy defined as code (reproducible retention)
- All 6 CAF tags present

### ❌ Gaps
- **Resource reference mismatch (`azurerm_storage_account.main` vs `.this`) in diagnostic settings** — highest-priority fix; pattern will not deploy as-is
- No monitor alert for backup job failures
- No backup health alert or Azure Backup report configured

---

## Performance Efficiency

### ✅ Compliant
- Blob versioning enables fine-grained point-in-time recovery
- Change feed enables incremental backup tracking

### ❌ Gaps
- LRS only — no ZRS/GRS for regional outage resilience
- No throughput monitoring on backup operations

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | In `azurerm_monitor_diagnostic_setting`, change `azurerm_storage_account.main.id` → `azurerm_storage_account.this.id` (or rename resource accordingly) |
| High | No GRS redundancy | Change `account_replication_type` to `"GRS"` or `"GZRS"` for both storage account and backup vault |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network rules | Add `network_rules { default_action = "Deny" }` with AzureServices bypass on storage account |
| Medium | No private endpoint | Add `azurerm_private_endpoint` for blob storage |
| Low | No backup alert | Add `azurerm_monitor_metric_alert` for backup job failure count |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. Resource reference bug is the blocker — pattern will not deploy without the `.main` → `.this` fix. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `.main` vs `.this` resource reference mismatch is a systemic issue across multiple storage patterns — fix as a batch.
- Upgrading to GZRS provides both zone and geo redundancy, which is the recommended default for any backup-focused storage account.
