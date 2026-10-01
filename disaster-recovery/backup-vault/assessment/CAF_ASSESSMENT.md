# CAF Assessment — Backup Vault

**Last assessed:** 2026-10-02
**Pattern:** `disaster-recovery/backup-vault/`
**Source:** https://learn.microsoft.com/en-us/azure/backup/backup-vault-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 2/5 | ✅ 4/5 |
| Security | ⚠️ Partial 2/6 | ✅ 5/6 |
| Cost Optimization | ⚠️ Partial 2/4 | ✅ 4/4 |
| Operational Excellence | ❌ 1/5 | ⚠️ Partial 4/5 |
| Performance Efficiency | ⚠️ Partial 2/4 | ✅ 3/4 |

**Sandbox score:** ~52% — broken references will cause plan failure; critical fixes required before any deployment
**Production score (hardening applied):** ~80% — viable after reference fixes and private endpoint addition

---

## Reliability

### ✅ Compliant
- `GeoRedundant` redundancy on vault — data replicated to secondary region
- Blob backup policy with P30D (30-day) retention — adequate recovery window
- `SystemAssigned` managed identity on vault — secure credential-free operations
- CAF tags applied — resource inventory and cost attribution

### ❌ Gaps
- **Critical:** Diagnostic setting references `azurerm_backup_vault.main` but vault resource is `azurerm_backup_vault.this` — **will fail `terraform plan`**. **Fix all `.main` references to `.this` immediately.**
- Log Analytics workspace references wrong resource group — LAW lookup will fail at plan time. **Fix LAW reference to use correct RG.**

---

## Security

### ✅ Compliant
- `SystemAssigned` managed identity — no stored credentials for vault operations
- `GeoRedundant` storage — geo-encrypted backup data replication
- CAF tags with DataClassification support

### ❌ Gaps
- **Critical:** Broken diagnostic setting reference (`.main` → `.this`) prevents any security logging from being configured. **Fix reference before deployment.**
- No private endpoint on vault — backup traffic is public. **Add `azurerm_private_endpoint` for the Backup vault.**
- No immutability policy on vault — backup data can be deleted. **Consider enabling vault immutability for ransomware protection.**

---

## Cost Optimization

### ✅ Compliant
- `GeoRedundant` vault justifies cost through cross-region restore capability
- Blob policy P30D retention is minimal/cost-appropriate for sandbox

### ❌ Gaps
- No budget alert — vault costs scale with protected data volume. **Add `azurerm_consumption_budget_resource_group`.**
- Only blob backup policy defined — AKS and disk policies absent, leading to scope uncertainty. **Add AKS + managed disk backup policies to clarify scope and cost.**

---

## Operational Excellence

### ✅ Compliant
- `SystemAssigned` MI on vault — operationally secure identity model

### ❌ Gaps
- **Critical:** Diagnostic setting broken reference (`.main`) — operational logging is non-functional until fixed. **Fix `.main` → `.this`.**
- **Critical:** LAW references wrong resource group — workspace lookup will fail. **Fix LAW data source RG reference.**
- No AKS or disk backup policies defined alongside blob policy — vault scope is incomplete. **Add additional backup policies.**
- No backup failure alert configured. **Add `azurerm_monitor_metric_alert` for backup job failures.**

---

## Performance Efficiency

### ✅ Compliant
- `GeoRedundant` storage — geo-distributed backup data access
- Blob backup policy is lightweight and does not impact workload performance

### ❌ Gaps
- Only blob policy defined — disk and AKS backup policies have different performance profiles. **Add disk and AKS policies to complete coverage.**
- No instant restore tier (`operational_tier`) configured on blob policy for fast recovery. **Evaluate operational tier for low-RTO scenarios.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken diagnostic + LAW references | Fix all `.main` → `.this` in diagnostic setting and LAW data source RG reference | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No private endpoint for vault | Add `azurerm_private_endpoint` for Backup vault | [ ] |
| Low | Only blob backup policy | Add AKS and managed disk backup policies alongside blob policy | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% / ~80% | Initial full 5-pillar assessment. Critical broken references identified; private endpoint and budget gaps noted. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `.main` → `.this` reference mismatch is a copy-paste error from another pattern. Search all `.tf` files in this pattern for `.main` and validate each reference is intentional.
- The LAW wrong-RG reference is a second independent critical bug — both must be fixed before `terraform plan` will succeed.
- Backup vault (as distinct from Recovery Services vault) is the correct resource for blob, disk, and AKS backups; Recovery Services vault is for VM and SQL backups. Ensure the policy type matches the vault type.
