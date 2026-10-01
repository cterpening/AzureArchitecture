# CAF Assessment — devops/site-recovery

**Date:** 2026-10-02
**Score:** ~68%
**Reference:** https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ⚠️ | Full ASR chain wired; no replicated VM resource; diagnostic ref broken |
| Security | ⚠️ | SystemAssigned MI on vault; no private endpoint |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ⚠️ | 90-day LAW retention; dual-region VNets + DR network mapping; broken diagnostic ref |
| Performance Efficiency | ✅ | Full fabric + container + mapping + network-mapping chain deployed |

---

## Strengths

- Full ASR fabric → container → mapping → network-mapping chain wired across dual regions
- 90-day Log Analytics Workspace retention configured
- Dual-region VNets and DR network mapping present
- `SystemAssigned` managed identity on Recovery Services vault
- Full CAF tag set applied

---

## Gaps

- Diagnostic setting references `azurerm_recovery_services_vault.asr` (or `.main`) but vault is declared as `.this` — **will fail `terraform plan`**
- No `azurerm_site_recovery_replicated_vm` resource — no actual VM replication configured
- No private endpoint on Recovery Services vault
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Fix diagnostic setting reference | Change `azurerm_recovery_services_vault.asr` / `.main` → `azurerm_recovery_services_vault.this` |
| High | Add replicated VM example | `azurerm_site_recovery_replicated_vm` with managed disk replication config for at least one example VM |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Add private endpoint on vault | `azurerm_private_endpoint` targeting `AzureBackup` sub-resource on the vault |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
