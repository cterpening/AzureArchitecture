# CAF Assessment — IoT Hub with DPS

**Last assessed:** 2026-10-02
**Pattern:** `industry/iot-hub-dps/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 0/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 9/24 total checks passed (~38%)

---

## Reliability

### ✅ Compliant
- `azurerm_iothub_dps` with `allocation_policy = "Hashed"` and `apply_allocation_policy = true` — devices load-balanced across linked hubs
- `azurerm_user_assigned_identity` created separately for downstream assignment, enabling managed identity patterns

### ❌ Gaps
- `azurerm_iothub` has no fallback route, message routing, or cloud-to-device configuration — bare minimum provisioning only
- No secondary IoT Hub or geo-redundancy configuration
- No storage account or archive path for telemetry data

---

## Security

### ✅ Compliant
- `azurerm_user_assigned_identity` defined (`id-iot-hub-dps`) for service-to-service auth without shared keys
- `azurerm_monitor_diagnostic_setting` captures `allLogs` and `AllMetrics` for DPS operations

### ❌ Gaps
- No Key Vault for certificate management — IoT Hub DPS X.509 and TPM attestation certificates not managed
- No private endpoints for IoT Hub or DPS
- No network security group or VNet integration
- No customer-managed key encryption
- `azurerm_iothub` has no managed identity block

---

## Cost Optimization

### ✅ Compliant
- _(none — no cost management controls defined)_

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- IoT Hub SKU (`S1`) and DPS capacity hardcoded with no parameterisation for right-sizing
- `azurerm_log_analytics_workspace` retention hardcoded to 30 days; no commitment tier
- No lifecycle or purge policy for device registry data

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting` on `azurerm_iothub_dps` with `allLogs` and `AllMetrics`
- `azurerm_log_analytics_workspace` deployed with `PerGB2018` SKU
- Local naming helpers (`local.workspace_name`, `local.iothub_name`, `local.dps_name`) from `locals.tf`

### ❌ Gaps
- No diagnostic setting on `azurerm_iothub` — device telemetry and connection logs not captured
- No `azurerm_monitor_metric_alert` or action group for device provisioning failures or hub capacity

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_iothub_dps` `allocation_policy = "Hashed"` distributes provisioning load evenly
- DPS is a managed service with platform-level scaling

### ❌ Gaps
- IoT Hub capacity (`capacity = 1`, S1 SKU) not parameterised — limits message throughput to 400K messages/day/unit
- No message routing or fan-out to Event Hubs for downstream processing at scale

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No Key Vault | Add `azurerm_key_vault` for X.509 certificate storage and device provisioning secrets | [ ] |
| High | No private endpoints | Add private endpoints for IoT Hub and DPS | [ ] |
| High | No IoT Hub diagnostics | Add `azurerm_monitor_diagnostic_setting` targeting `azurerm_iothub.main` | [ ] |
| Medium | IoT Hub parameterisation | Make SKU and capacity variables; add fallback route and cloud-to-device config | [ ] |
| Medium | No alerting | Add `azurerm_monitor_metric_alert` for DPS provisioning failures and IoT Hub message count | [ ] |
| Medium | No message routing | Add Event Hubs and routing endpoint for downstream telemetry processing | [ ] |
| Low | No CMK | Add customer-managed key for storage and IoT Hub encryption | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~38% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

This pattern provides minimal DPS + IoT Hub provisioning — `main.tf` only has provider config and the RG/identity/diagnostic boilerplate; the actual IoT resources are in `iot.tf`. The implementation is significantly less complete than `industry/iot-hub-architecture/`. Consider this a starter scaffold; substantial work is needed before production use. The `azurerm_user_assigned_identity` is defined but not assigned to any resource in the current codebase.
