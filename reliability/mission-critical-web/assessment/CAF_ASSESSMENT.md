# CAF Assessment — Mission-Critical Web

**Last assessed:** 2026-10-02
**Pattern:** `reliability/mission-critical-web/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 checks |
| Security | ⚠️ Partial | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 15/24 total checks passed (~63%)

---

## Reliability

### ✅ Compliant
- Dual AKS clusters (`azurerm_kubernetes_cluster.primary` and `.secondary`) across two regions (`var.location` and `var.location_secondary`)
- Both AKS clusters have `zones = ["1", "2", "3"]` on `default_node_pool` — zone-redundant compute
- `azurerm_cosmosdb_account` with `multiple_write_locations_enabled = true` and `zone_redundant = true` in both geo-locations — active-active data layer
- `azurerm_cdn_frontdoor_profile` Premium SKU with diagnostic settings — global load balancer with health probe routing

### ❌ Gaps
- `azurerm_cosmosdb_account` uses `BoundedStaleness` consistency — introduces up to 10-second lag; evaluate `Strong` or `Session` depending on application tolerance

---

## Security

### ✅ Compliant
- `azurerm_cdn_frontdoor_profile` Premium SKU — supports WAF policies (not yet attached in this pattern)
- `azurerm_user_assigned_identity` shared across both AKS clusters — managed identity for cluster operations

### ❌ Gaps
- No WAF policy (`azurerm_cdn_frontdoor_firewall_policy`) attached to Front Door — Premium SKU present but WAF not enabled
- No `azurerm_key_vault` defined — no secrets or certificate management
- No private endpoints for Cosmos DB or AKS API server
- No customer-managed key encryption for Cosmos DB
- `azurerm_kubernetes_cluster` has no RBAC or Azure AD integration configured (`azure_active_directory_role_based_access_control` block absent)

---

## Cost Optimization

### ✅ Compliant
- `azurerm_cosmosdb_account` `BoundedStaleness` consistency with dual-write regions provides cost-efficient multi-region writes without session-per-client overhead

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budgets for `primary` and `secondary` resource groups with 80% alert
- Both AKS clusters have fixed `node_count = 3` with no autoscale configuration — cost scales linearly with node count
- Front Door Premium SKU has higher cost than Standard; WAF should be enabled to justify the premium

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.afd` captures `FrontDoorAccessLog` and `FrontDoorHealthProbeLog` — global routing visibility
- `azurerm_monitor_diagnostic_setting` on both AKS clusters captures `kube-apiserver`, `kube-controller-manager`, and `AllMetrics`
- `azurerm_monitor_diagnostic_setting.cosmos` captures `DataPlaneRequests` and `Requests` metric
- `azurerm_log_analytics_workspace` with 90-day retention in primary region

### ❌ Gaps
- No `azurerm_monitor_metric_alert` or action group defined — no automated alerting despite comprehensive diagnostic settings

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_cosmosdb_account` active-active multi-write with `zone_redundant = true` in both regions — lowest-latency writes regardless of region
- Both AKS clusters use `Standard_D4s_v3` (4 vCPU / 16 GB) node VMs with zone balancing
- Front Door Premium routes to lowest-latency origin with health probes every 30 seconds
- `multiple_write_locations_enabled = true` eliminates cross-region write latency for Cosmos DB

### ❌ Gaps
- _(none — all 4 checks pass)_

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No WAF policy | Add `azurerm_cdn_frontdoor_firewall_policy` in Prevention mode and attach via security policy | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` for primary and secondary RGs with 80% alert | [ ] |
| High | No Key Vault | Add `azurerm_key_vault` in primary region for certificate and secret management | [ ] |
| High | No AKS RBAC | Add `azure_active_directory_role_based_access_control` block to both AKS clusters | [ ] |
| Medium | No autoscale | Add `enable_auto_scaling = true` with `min_count`/`max_count` to AKS node pools | [ ] |
| Medium | No private endpoints | Add private endpoints for Cosmos DB and AKS API server | [ ] |
| Medium | No alerting | Add `azurerm_monitor_metric_alert` and action group for AKS and Cosmos DB | [ ] |
| Low | Consistency level review | Evaluate Cosmos DB consistency from `BoundedStaleness` based on application requirements | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

Compared to `reliability/mission-critical-baseline/`, this pattern uses AKS instead of a generic compute reference and adds Cosmos DB multi-write. The Front Door uses Premium SKU but has no WAF policy attached — this is a significant security gap since the pattern is explicitly labelled mission-critical. No Key Vault is present in the entire pattern. The diagnostic coverage is good (AFD, both AKS clusters, Cosmos DB) but no alerting is wired to it.
