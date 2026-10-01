# CAF Assessment — Multi-Region Active-Active

**Last assessed:** 2026-10-02
**Pattern:** `reliability/multi-region-active-active/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 checks |
| Security | ⚠️ Partial | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 14/24 total checks passed (~58%)

---

## Reliability

### ✅ Compliant
- Primary and secondary `azurerm_linux_web_app` in separate resource groups (`rg-*-primary-*`, `rg-*-secondary-*`) across two regions — true geographic redundancy
- `azurerm_cdn_frontdoor_origin` for both origins has `priority = 1` and `weight = 500` — equal-weight active-active routing
- `azurerm_cdn_frontdoor_origin_group` health probe on `/health` every 30 seconds with `successful_samples_required = 3` — automatic failover on origin failure
- `azurerm_cdn_frontdoor_route` has `https_redirect_enabled = true` and `forwarding_protocol = "HttpsOnly"` — encrypted transit enforced

### ❌ Gaps
- No shared data layer (Cosmos DB, Azure SQL geo-replica, or Redis) defined — app is stateless at the Terraform level; data tier resilience not demonstrated
- `azurerm_monitor_diagnostic_setting.main` references `azurerm_storage_account.primary` which is not defined in `main.tf` — will fail at plan time

---

## Security

### ✅ Compliant
- Both `azurerm_linux_web_app` instances have `identity { type = "SystemAssigned" }` — managed identity enabled
- `azurerm_cdn_frontdoor_route` enforces HTTPS-only forwarding with redirect — no plaintext traffic

### ❌ Gaps
- No WAF policy on `azurerm_cdn_frontdoor_profile` (Standard SKU — WAF requires Premium SKU upgrade)
- No `azurerm_key_vault` — no secrets or certificate management
- No private endpoints or VNet integration for App Service
- No customer-managed key encryption
- `azurerm_linux_web_app` `site_config { always_on = true }` only — no HTTPS enforcement, minimum TLS version, or IP restrictions set

---

## Cost Optimization

### ✅ Compliant
- Both App Service Plans use `P1v3` SKU with `always_on = true` — consistently sized for active-active without over-provisioning

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold for both region RGs
- No autoscale on either App Service Plan — fixed capacity regardless of traffic
- Front Door Standard SKU chosen (cost-appropriate) but no CDN caching rules to reduce origin traffic

---

## Operational Excellence

### ✅ Compliant
- `azurerm_log_analytics_workspace` deployed in primary region
- `azurerm_monitor_diagnostic_setting` defined (though broken — see Reliability gap)
- Consistent `local.tags` with `Environment`, `Workload`, `Owner`, `CostCenter`, `DataClassification`

### ❌ Gaps
- `azurerm_monitor_diagnostic_setting.main` targets `azurerm_storage_account.primary` which does not exist — **Terraform plan will fail**
- No diagnostic setting for Front Door profile or App Service instances
- No `azurerm_monitor_metric_alert` or action group — no alerting on origin health or App Service errors

---

## Performance Efficiency

### ✅ Compliant
- Equal-weight active-active routing (`priority = 1`, `weight = 500` on both origins) maximises geographic load distribution
- `sample_size = 4`, `successful_samples_required = 3` in origin group — responsive failover without false positives
- Both App Service Plans independently sized — no shared plan contention
- Front Door Standard provides global anycast edge acceleration for static and dynamic content

### ❌ Gaps
- _(none — all 4 checks pass)_

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken diagnostic setting | Remove or fix `azurerm_monitor_diagnostic_setting.main` reference to undefined `azurerm_storage_account.primary` | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` for primary and secondary RGs with 80% alert | [ ] |
| High | No Key Vault | Add `azurerm_key_vault` in primary region for secrets management | [ ] |
| High | No data tier | Add `azurerm_cosmosdb_account` with multi-write geo-locations to demonstrate full active-active pattern | [ ] |
| Medium | Upgrade to Front Door Premium | Upgrade to `Premium_AzureFrontDoor` and add `azurerm_cdn_frontdoor_firewall_policy` in Prevention mode | [ ] |
| Medium | No App Service diagnostics | Add `azurerm_monitor_diagnostic_setting` for both `azurerm_linux_web_app` resources | [ ] |
| Medium | No autoscale | Add `azurerm_monitor_autoscale_setting` for both App Service Plans | [ ] |
| Medium | HTTPS enforcement | Add `https_only = true` and `minimum_tls_version = "1.2"` to `site_config` | [ ] |
| Low | CDN caching rules | Add `azurerm_cdn_frontdoor_rule_set` with cache rules to reduce origin load | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

The active-active routing topology is correctly implemented via Azure Front Door with equal-weight origins and health probes. However, two blocking issues exist: (1) `azurerm_monitor_diagnostic_setting.main` references `azurerm_storage_account.primary` which is not defined anywhere in the codebase — this will cause a `terraform plan` failure; (2) there is no shared data layer, so the pattern demonstrates compute-layer active-active only. For a complete active-active reference, add a geo-redundant Cosmos DB or Azure SQL with active-geo-replication.
