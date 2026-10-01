# CAF Assessment — IoT Central

**Last assessed:** 2026-10-02
**Pattern:** `industry/iot-central/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 10/24 total checks passed (~42%)

---

## Reliability

### ✅ Compliant
- `azurerm_iotcentral_application` with `identity { type = "SystemAssigned" }` uses managed platform with built-in HA
- `azurerm_log_analytics_workspace` deployed for monitoring continuity

### ❌ Gaps
- No secondary region or geo-redundancy for IoT Central application (platform limitation, but no compensating controls documented)
- No `azurerm_monitor_metric_alert` for device connectivity loss or ingestion failures
- IoT Central itself is SaaS — no custom `availability_zones` or failover resources defined

---

## Security

### ✅ Compliant
- `azurerm_iotcentral_application` has `identity { type = "SystemAssigned" }` enabling managed identity for downstream integrations
- `azurerm_monitor_diagnostic_setting` captures `allLogs` and `AllMetrics` to Log Analytics

### ❌ Gaps
- No private endpoints — IoT Central does not natively support VNet injection, but no compensating network controls defined
- No Key Vault deployed for storing exported data credentials or API tokens
- No customer-managed key for IoT Central data encryption (platform limitation — document as deferred)
- No IP allowlist or network rule on the IoT Central application

---

## Cost Optimization

### ✅ Compliant
- `azurerm_iotcentral_application` SKU parameterised via `var.sku` enabling right-sizing (ST0/ST1/ST2)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- No data export destination (Event Hubs / storage) cost modelling
- `azurerm_log_analytics_workspace` retention is hardcoded to 30 days; no commitment tier

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting` configured with `category_group = "allLogs"` and `AllMetrics`
- `azurerm_log_analytics_workspace` deployed with `PerGB2018` SKU
- Resource naming uses locals (`local.app_name`, `local.resource_group_name`) from `locals.tf`

### ❌ Gaps
- No `azurerm_monitor_metric_alert` or action group for device or ingestion failure notifications
- No tagging policy; `local.tags` defined in `locals.tf` but `DataClassification` and `Owner` tags not validated in `variables.tf`

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_iotcentral_application` is a managed SaaS platform with automatic scaling
- `var.sku` allows selection of message-tier capacity (ST1 = 400K messages/day, ST2 = 10M messages/day)

### ❌ Gaps
- No data export to Event Hubs for high-throughput downstream processing
- No caching layer for device state queries from downstream applications

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No Key Vault | Add `azurerm_key_vault` for storing data export connection strings and API tokens | [ ] |
| Medium | No alerting | Add `azurerm_monitor_action_group` and `azurerm_monitor_metric_alert` for device connectivity | [ ] |
| Medium | No data export | Define Event Hubs namespace and IoT Central data export rule for downstream analytics | [ ] |
| Medium | Hardcoded retention | Parameterise `retention_in_days` in `azurerm_log_analytics_workspace` | [ ] |
| Low | Tag validation | Add `Owner` and `DataClassification` to required variables in `variables.tf` | [ ] |
| Low | CMK (deferred) | Document that IoT Central CMK is a platform limitation; revisit when GA | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~42% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

IoT Central is a managed SaaS platform; several CAF controls (VNet injection, CMK, zone-pinning) are not natively supported. These should be documented as accepted platform limitations rather than gaps. The main implementation is split across `main.tf` (provider, RG, Log Analytics, diagnostics) and `iotcentral.tf` (the application resource). The `variables.tf` and `locals.tf` files define naming and SKU configuration.
