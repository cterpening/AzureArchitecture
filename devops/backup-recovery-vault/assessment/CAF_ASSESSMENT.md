# CAF Assessment — devops/backup-recovery-vault

**Date:** 2026-10-02
**Score:** ~70%
**Reference:** https://learn.microsoft.com/en-us/azure/backup/backup-azure-recovery-services-vault-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ⚠️ | GeoRedundant storage + cross-region restore; no paired DR vault; no site recovery pairing |
| Security | ⚠️ | Three diagnostic categories with retention; immutability defaults to Disabled |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ✅ | File share backup policy + VM policy; `immutability_state` exposed as variable |
| Performance Efficiency | ✅ | `cross_region_restore_enabled = true`; GeoRedundant storage configured |

---

## Strengths

- `GeoRedundant` storage replication with `cross_region_restore_enabled = true`
- `immutability_state` variable exposed for operator control
- Three diagnostic log categories configured with retention periods
- File share backup policy alongside VM backup policy
- Full CAF tag set applied

---

## Gaps

- `immutability_state` defaults to `Disabled` — vaults are not protected against accidental or malicious deletion by default
- No private endpoint for vault
- No budget alert
- No paired DR vault for complete business continuity topology

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| High | Change immutability default | Set `immutability_state` variable default to `"Unlocked"` (allows reversal before locking permanently) |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Add private endpoint for vault | `azurerm_private_endpoint` targeting `AzureBackup` sub-resource |
| Low | Add paired DR vault | Deploy a second `azurerm_recovery_services_vault` in a secondary region for full BC topology |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
