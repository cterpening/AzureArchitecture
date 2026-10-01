# CAF Assessment — Deployment Stamps

**Last assessed:** 2026-10-02
**Pattern:** `reliability/deployment-stamps/`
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
- `azurerm_traffic_manager_profile` with `traffic_routing_method = "Weighted"` and HTTPS health probes on `/health` — active-active traffic distribution across stamps
- Per-stamp `azurerm_resource_group.stamp` created via `for_each` — stamps are isolated failure domains
- Traffic Manager `monitor_config` with `tolerated_number_of_failures = 3` before endpoint removal — prevents flapping
- `azurerm_traffic_manager_azure_endpoint` created per stamp at equal `weight = 100` — balanced load distribution

### ❌ Gaps
- All stamps deployed to the same `var.location` — not true geo-redundancy; stamps should span regions for zone/region failure isolation

---

## Security

### ✅ Compliant
- `azurerm_linux_web_app.stamp` has `identity { type = "SystemAssigned" }` — managed identity enabled per stamp
- `azurerm_monitor_diagnostic_setting` for Traffic Manager captures `ProbeHealthStatusEvents`

### ❌ Gaps
- No `azurerm_key_vault` defined — no secrets or certificate management for web apps
- No private endpoints or VNet integration for App Service stamps
- No WAF or Front Door Premium in front of Traffic Manager for DDoS and OWASP protection
- No customer-managed key encryption
- `azurerm_linux_web_app.stamp` `site_config {}` is empty — no HTTPS enforcement, min TLS version, or CORS policy

---

## Cost Optimization

### ✅ Compliant
- `var.stamp_count` (default 2) allows right-sizing the number of stamps deployed

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold (one budget per stamp RG + global RG)
- `azurerm_service_plan.stamp` hardcoded to `P1v3` — no variable for SKU right-sizing
- No autoscale configuration on `azurerm_service_plan.stamp`

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.tm` captures Traffic Manager probe health events
- `azurerm_monitor_diagnostic_setting.app` captures `AppServiceHTTPLogs`, `AppServiceConsoleLogs`, and `AllMetrics` per stamp
- `azurerm_log_analytics_workspace` global workspace aggregates logs from all stamps
- Stamps tagged with `StampIndex` key for cross-stamp query filtering in Log Analytics

### ❌ Gaps
- No `azurerm_monitor_metric_alert` for Traffic Manager endpoint degradation or App Service response time

---

## Performance Efficiency

### ✅ Compliant
- `for_each` stamp pattern allows horizontal scale-out by incrementing `var.stamp_count`
- Each stamp has an independent `azurerm_service_plan` — no shared App Service Plan contention
- Traffic Manager weighted routing provides even load distribution across stamps
- `azurerm_traffic_manager_profile` DNS TTL of 30 seconds enables fast endpoint failover

### ❌ Gaps
- _(none — all 4 checks pass)_

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` per stamp and global RG with 80% alert | [ ] |
| High | Single region | Parameterise stamp locations to span multiple Azure regions | [ ] |
| High | No Key Vault | Add `azurerm_key_vault` in global RG for certificate and secret management | [ ] |
| High | No HTTPS enforcement | Add `site_config { minimum_tls_version = "1.2"; https_only = true }` to `azurerm_linux_web_app.stamp` | [ ] |
| Medium | No WAF | Add Azure Front Door Premium with WAF policy in front of Traffic Manager | [ ] |
| Medium | No autoscale | Add `azurerm_monitor_autoscale_setting` per stamp App Service Plan | [ ] |
| Medium | No endpoint alerts | Add `azurerm_monitor_metric_alert` for Traffic Manager endpoint health | [ ] |
| Low | App Service SKU variable | Parameterise `sku_name` on `azurerm_service_plan.stamp` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

The deployment stamp pattern is well-structured: `for_each` over a computed `local.stamps` list, per-stamp resource groups, independent App Service Plans and apps, and Traffic Manager as the global entry point. The primary architectural gap is that all stamps share the same `var.location` — for true fault isolation, stamps must be deployed to different Azure regions. The `azurerm_linux_web_app.stamp` `site_config {}` block is currently empty; HTTPS enforcement and TLS version are not set.
