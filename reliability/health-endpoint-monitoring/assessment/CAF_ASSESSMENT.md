# CAF Assessment — Health Endpoint Monitoring

**Last assessed:** 2025-01-25
**Pattern:** `reliability/health-endpoint-monitoring/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/6 | ✅ 5/6 |
| Security | ⚠️ Partial 4/6 | ✅ 5/6 |
| Cost Optimization | ✅ 4/5 | ✅ 4/5 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 4/5 |

**Sandbox score:** ~72% (21/29 checks passed)
**Production score (hardening applied):** ~86% (25/29 checks passed)

---

## Reliability

### ✅ Compliant
- Availability web test pings from 3 independent geographic locations — single-region network blip does not suppress alert
- PT15M rolling window on the metric alert reduces false-positive noise
- `https_only = true` enforced — no unencrypted traffic
- Application Insights workspace-based — no data loss if component is temporarily unavailable
- Diagnostic setting unconditionally routes Web App logs to Log Analytics

### ❌ Gaps
- `app_service_sku = "B1"` default — Basic tier carries **no Microsoft SLA** (0% uptime commitment). **Upgrade default to `"S1"` for any non-dev deployment.**
- No autoscale rule — sustained traffic spikes can exhaust single-instance capacity without horizontal scale-out. **Add `azurerm_monitor_autoscale_setting`.**

---

## Security

### ✅ Compliant
- `SystemAssigned` managed identity on the Web App — no stored credentials
- `https_only = true` — TLS enforced at the platform level
- All 6 CAF tags present in `locals.tf` (`Environment`, `Workload`, `ManagedBy = "Terraform"`, `Owner`, `CostCenter`, `DataClassification`)
- Application Insights connection string passed via app setting — not hardcoded in Terraform state as plaintext
- Web test validates TLS certificate with 7-day remaining-lifetime threshold

### ❌ Gaps
- No VNet integration — Web App and Log Analytics are publicly reachable. **Add `azurerm_app_service_virtual_network_swift_connection` + private endpoints for production.**
- No Key Vault integration — if the application needs secrets, they would be stored as plain app settings. **Add `azurerm_key_vault` and use Key Vault references.**

---

## Cost Optimization

### ✅ Compliant
- `B1` default keeps sandbox cost low (~$13/month for the App Service Plan)
- Log Analytics on `PerGB2018` — pay-per-use, no upfront commitment
- `retention_in_days = 30` default — minimal log storage cost
- Standard web test has no additional per-test cost beyond Application Insights data ingestion

### ❌ Gaps
- No budget alert resource deployed. **Add `azurerm_consumption_budget_resource_group` with a threshold and action group.**

---

## Operational Excellence

### ✅ Compliant
- Separate `main.tf`, `locals.tf`, `variables.tf`, `outputs.tf` — clean file layout
- `random_string` suffix prevents naming collisions across environments
- All 6 CAF tags applied to every resource via `local.common_tags`
- Availability web test and metric alert deployed unconditionally — observability is not opt-in
- `health_check_path` is a variable — path can be customised per workload without editing HCL
- Diagnostic setting uses `category_group = "allLogs"` — forward-compatible with new log categories
- Key outputs exposed: hostname, principal_id, health endpoint URL, web test ID, alert ID

### ❌ Gaps
- No `azurerm_monitor_action_group` wired to the metric alert — alert fires but notifies nobody by default. **Add an action group variable or resource.**

---

## Performance Efficiency

### ✅ Compliant
- Application Insights collects request latency, exception rate, and dependency duration out of the box via auto-instrumentation (`ApplicationInsightsAgent_EXTENSION_VERSION = "~3"`)
- Health check path on App Service routes unhealthy instances out of the load balancer
- Web test timeout of 30 s catches genuine latency regressions

### ❌ Gaps
- `always_on = false` default — cold starts on B1 inflate p99 response times. **Set `always_on = true` when using Standard+ tier.**
- No autoscale — single instance cannot horizontally scale under load. **Add `azurerm_monitor_autoscale_setting` for Standard+ plans.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | `B1` default — no SLA | Change `app_service_sku` default to `"S1"` and document B1 as dev-only in README | [ ] |
| High | No action group on metric alert | Add `azurerm_monitor_action_group` resource and `action` block on the alert | [ ] |
| Medium | No autoscale | Add `azurerm_monitor_autoscale_setting` targeting the App Service Plan | [ ] |
| Medium | No VNet integration | Add `azurerm_app_service_virtual_network_swift_connection` + private endpoints | [ ] |
| Medium | `always_on = false` | Change default to `true`; add a validation note about B1 limitation | [ ] |
| Low | No budget alert | Add `azurerm_consumption_budget_resource_group` with configurable threshold | [ ] |
| Low | No Key Vault integration | Add `azurerm_key_vault` + Key Vault reference app settings | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2025-01-25 | IBM Bob | ~72% / ~86% | Initial assessment against Terraform IaC. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `B1` SKU default is the single most impactful gap: it has no SLA and disqualifies the pattern from availability zone support, VNet integration, and staging slots. All production deployments must use `S1` or higher.
- The availability web test uses the GA `azurerm_application_insights_standard_web_test` resource (not the deprecated classic ping test), which supports richer validation including TLS certificate expiry checks.
- The metric alert has no action group by default — this is intentional to keep the pattern self-contained, but it must be wired before the alert is operationally useful.
