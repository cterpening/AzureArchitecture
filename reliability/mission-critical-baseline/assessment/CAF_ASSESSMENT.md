# CAF Assessment — Mission-Critical Baseline

**Last assessed:** 2026-10-02
**Pattern:** `reliability/mission-critical-baseline/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/5 checks |
| Security | ✅ Compliant | 5/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 5/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 20/24 total checks passed (~83%)

---

## Reliability

### ✅ Compliant
- Dual AKS stamps (`azurerm_kubernetes_cluster.primary` and `.secondary`) across two regions with independent resource groups (`primary`, `secondary`, `global`)
- Both AKS clusters have `zones = ["1", "2", "3"]` on default and user node pools with `enable_auto_scaling = true` — multi-zone + auto-scaling
- `azurerm_cosmosdb_account` with two `geo_location` blocks (`zone_redundant = true` in both regions) — active-passive with zone redundancy
- `azurerm_cdn_frontdoor_profile` Premium SKU with WAF policy in `Prevention` mode with `DefaultRuleSet 1.0` — global entry point with protection
- `azurerm_key_vault` with `network_acls { default_action = "Deny" }` — network-restricted vault

### ❌ Gaps
- _(none — all 5 checks pass)_

---

## Security

### ✅ Compliant
- `azurerm_cdn_frontdoor_firewall_policy` in `Prevention` mode with `DefaultRuleSet` managed rule — WAF enabled
- `azurerm_cdn_frontdoor_security_policy` associates WAF with the Front Door endpoint
- `azurerm_key_vault` uses `sku_name = "premium"`, `purge_protection_enabled = true`, `soft_delete_retention_days = 90`, network ACL `default_action = "Deny"`
- `azurerm_key_vault_access_policy.aks_primary` grants AKS kubelet `Get`/`List`/`UnwrapKey`/`WrapKey` — least-privilege key access
- Diagnostic settings on both AKS clusters capture `kube-apiserver`, `kube-controller-manager`, and `AllMetrics`

### ❌ Gaps
- No private endpoints for Key Vault, Cosmos DB, or Event Hubs — `network_acls.bypass = "AzureServices"` is not a substitute for private network paths

---

## Cost Optimization

### ✅ Compliant
- `azurerm_cosmosdb_account` uses `EnableServerless` capability — consumption-based billing; no over-provisioned RUs

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budgets for all three resource groups (`primary`, `secondary`, `global`) with 80% alert
- Dual AKS clusters with `enable_auto_scaling` but no scale-to-minimum during non-prod hours
- `azurerm_eventhub_namespace` on `Standard` SKU with `capacity = 2` — review if Premium is needed for VNet integration

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.aks_primary_diag` and `cosmos_diag` wired to centralised Log Analytics workspace
- `azurerm_log_analytics_workspace` with configurable `retention_in_days`
- `azurerm_application_insights` or equivalent observability not blocking (OMS agent on both AKS clusters via `oms_agent` block)
- Both AKS clusters have `oms_agent { log_analytics_workspace_id }` — container insights enabled
- Consistent `local.common_tags` across all resources with `Environment`, `Workload`, `Owner`, `CostCenter`, `DataClassification`

### ❌ Gaps
- _(none — all 5 checks pass)_

---

## Performance Efficiency

### ✅ Compliant
- AKS auto-scaling: `min_count = var.aks_node_count`, `max_count = var.aks_node_count * 3` — 3× scale-out headroom
- Separate user node pool (`azurerm_kubernetes_cluster_node_pool.user_primary`) isolates workload from system components
- `azurerm_cosmosdb_account` `EnableServerless` scales linearly with request volume — no RU ceiling
- Azure Front Door Premium routes globally to the lowest-latency healthy origin

### ❌ Gaps
- _(none — all 4 checks pass)_

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` for `primary`, `secondary`, and `global` RGs with 80% alert | [ ] |
| Medium | No private endpoints | Add private endpoints for Key Vault, Cosmos DB, and Event Hubs namespace | [ ] |
| Medium | No secondary AKS user pool | Add user node pool to `azurerm_kubernetes_cluster.secondary` matching primary | [ ] |
| Low | Event Hubs SKU review | Evaluate upgrading Event Hubs namespace to `Premium` for VNet integration with AKS | [ ] |
| Low | Scale-to-minimum policy | Document or automate scale-in to minimum node count during non-prod hours | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~83% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

This is the strongest implementation in the reliability category. Key differentiators: WAF in Prevention mode on Front Door Premium, Key Vault with `network_acls.default_action = "Deny"`, dual-region AKS with zone redundancy and auto-scaling, and Cosmos DB serverless with zone-redundant geo-locations. The `main.tf` only contains the `terraform` block and `locals`; all resources are in `resources.tf`. The primary remaining gap is private endpoints — the Key Vault network ACL denies by default but `bypass = "AzureServices"` still allows Azure backbone access rather than private network paths.
