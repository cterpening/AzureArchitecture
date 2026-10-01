# CAF Assessment — App Service Autoscale

**Last assessed:** 2026-10-02
**Pattern:** `web/app-service-autoscale/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ⚠️ Partial | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 4/4 checks |

**Overall:** ⚠️ Partial — 16/24 total checks passed (~67%)

---

## Reliability

### ✅ Compliant
- Production App Service Plan provisioned (`P1v3`) with dedicated computing capacity.
- Web App configured with `always_on = true` to prevent cold starts and ensure constant availability.
- Scale-out rules provisioned with CPU thresholds to handle unexpected traffic spikes.

### ❌ Gaps
- Single-region deployment without secondary failover or multi-region traffic routing.
- Zone redundancy (`zone_balancing_enabled = true`) not explicitly enabled on the App Service Plan.

---

## Security

### ✅ Compliant
- HTTPS enforced on Web App (`https_only = true`).
- System-assigned managed identity configured for Azure resource authentication (`identity { type = "SystemAssigned" }`).
- Diagnostic settings capture all application and platform log categories (`category_group = "allLogs"`).

### ❌ Gaps
- No private endpoints or VNet integration configured; Web App is exposed to the public internet.
- No customer-managed key (CMK) encryption enabled.
- Minimum TLS version (`min_tls_version = "1.2"`) not explicitly set in `site_config`.
- No Web Application Firewall (WAF) or Front Door fronting the web application.

---

## Cost Optimization

### ✅ Compliant
- Autoscale policy automatically scales in instances when CPU drops below 30% (`Threshold = 30`, `cooldown = PT10M`).
- Configurable minimum, default, and maximum instance counts.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- `P1v3` tier is costly for lower non-production environments if not adjusted via variables.

---

## Operational Excellence

### ✅ Compliant
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Comprehensive diagnostic settings attached to Web App (`azurerm_monitor_diagnostic_setting.main`).
- Modular infrastructure structure separating `autoscale.tf`, `locals.tf`, `main.tf`, `variables.tf`, and `outputs.tf`.
- Standard tagging scheme applied across all resources.

### ❌ Gaps
- No Application Insights instance linked to monitor application-level performance and dependency metrics.

---

## Performance Efficiency

### ✅ Compliant
- Dedicated Premium v3 compute plan (`P1v3`) with NVMe-backed storage and high CPU/RAM performance.
- Automated scale-out triggers on CPU > 70% with a 5-minute aggregation window.
- Scale-in rules provisioned with cooldown delay (10 mins) to prevent scale thrashing.
- Metrics streamed to Log Analytics for continuous capacity and latency tracking.

### ❌ Gaps
- None.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Public web endpoint exposure | Add VNet integration and Private Endpoints with Application Gateway/Front Door | [ ] |
| Medium | Missing Application Insights | Provision `azurerm_application_insights` and link to Web App settings | [ ] |
| Medium | TLS version enforcement | Add `minimum_tls_version = "1.2"` to `site_config` | [ ] |
| Low | Zone redundancy | Set `zone_balancing_enabled = true` on `azurerm_service_plan` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~67% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_App service infrastructure is cleanly partitioned across `autoscale.tf`, `locals.tf`, and `main.tf`._
