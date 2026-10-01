# CAF Assessment — devops/backup-disaster-recovery

**Date:** 2026-10-02
**Score:** ~65%
**Reference:** https://learn.microsoft.com/en-us/azure/backup/backup-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ⚠️ | Dual-region vaults deployed; no replication policy; DR vault lacks diagnostics |
| Security | ⚠️ | `soft_delete_enabled = true` on both vaults; no private endpoints |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ⚠️ | Diagnostic settings on primary vault; ASR fabric + container topology present |
| Performance Efficiency | ⚠️ | Daily + weekly + monthly retention tiers configured |

---

## Strengths

- Dual-region vaults deployed (primary + DR resource groups)
- `soft_delete_enabled = true` on both vaults
- Daily, weekly, and monthly retention tiers configured in backup policy
- Diagnostic settings configured on primary vault
- ASR fabric and container topology wired up

---

## Gaps

- No `azurerm_site_recovery_replication_policy` declared — ASR replication cannot function without one
- DR vault has no diagnostic setting — no visibility into DR vault operations
- No private endpoints on either vault
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| High | Add ASR replication policy | `azurerm_site_recovery_replication_policy` with RPO + recovery point retention settings |
| High | Add diagnostic setting for DR vault | Mirror primary vault diagnostic setting on `azurerm_recovery_services_vault` in DR RG |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Add private endpoints for both vaults | `azurerm_private_endpoint` targeting `AzureBackup` sub-resource on each vault |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
