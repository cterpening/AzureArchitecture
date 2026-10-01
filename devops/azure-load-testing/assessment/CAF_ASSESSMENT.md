# CAF Assessment — devops/azure-load-testing

**Date:** 2026-10-02
**Score:** ~60%
**Reference:** https://learn.microsoft.com/en-us/azure/load-testing/overview-what-is-azure-load-testing

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ⚠️ | Storage is LRS; no geo-redundancy for test artifacts |
| Security | ⚠️ | RBAC Load Test Contributor assigned; storage public access not disabled |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ✅ | Diagnostic settings with `allLogs` + `AllMetrics` on both resources |
| Performance Efficiency | ⚠️ | No private endpoint; load agents run over public network |

---

## Strengths

- `SystemAssigned` managed identity on both load test resource and storage account
- RBAC `Load Test Contributor` role assignment scoped appropriately
- Diagnostic settings configured with `allLogs` and `AllMetrics` categories
- Log Analytics Workspace linked for central log ingestion

---

## Gaps

- No private endpoint on load test resource or storage account
- Storage account uses LRS replication — test results have no geo-redundancy
- Storage account public blob access not explicitly disabled
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Add private endpoint for load test | `azurerm_private_endpoint` targeting load test resource |
| Medium | Restrict storage network access | `network_rules { default_action = "Deny", bypass = ["AzureServices"] }` |
| Medium | Disable storage public blob access | `allow_nested_items_to_be_public = false` on `azurerm_storage_account` |
| Low | Upgrade storage replication | Change `account_replication_type` from `LRS` to `GRS` for test artifact durability |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
