# CAF Assessment — Defender for IoT

**Last assessed:** 2026-10-02
**Pattern:** `security/defender-for-iot/`
**Source:** https://learn.microsoft.com/en-us/azure/defender-for-iot/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ❌ Non-compliant | 1/5 checks |
| Security | ⚠️ Partial | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 0/4 checks |
| Operational Excellence | ❌ Non-compliant | 1/5 checks |
| Performance Efficiency | ❌ Non-compliant | 1/4 checks |

**Overall:** ❌ Non-compliant — 5/24 total checks passed (~21%)

---

## Reliability

### ✅ Compliant
- `azurerm_resource_group.main` declared with `local.resource_group_name` and `local.tags` — resource group provisioning is structurally correct

### ❌ Gaps
- No `azurerm_iothub` defined — the core IoT Hub resource is missing; the pattern is a stub
- `azurerm_monitor_diagnostic_setting.main` references `azurerm_iothub.main` which does not exist — file fails `terraform validate`
- No `locals` block defined — `local.resource_group_name`, `local.tags` are referenced but never declared
- No variables defined — `var.location`, `var.tags` are referenced but not declared

---

## Security

### ✅ Compliant
- `azurerm_user_assigned_identity.main` defined — managed identity pattern established
- `azurerm_monitor_diagnostic_setting.main` targets IoT Hub with `allLogs` and `AllMetrics` (structurally correct even though the target resource is missing)

### ❌ Gaps
- No `azurerm_iothub` — without an IoT Hub there is nothing to protect; Defender for IoT cannot function
- No `azurerm_security_center_subscription_pricing` for IoT — Defender for IoT not enabled at subscription level
- No `azurerm_key_vault` — IoT Hub device provisioning service keys and connection strings need secure storage
- No private endpoint for IoT Hub — all device connections would traverse public internet

---

## Cost Optimization

### ✅ Compliant
- None

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- No `azurerm_log_analytics_workspace` defined — no telemetry sink, no cost baseline
- No IoT Hub SKU or tier defined — IoT Hub pricing varies significantly by tier (Free, S1, S2, S3); no cost annotation
- Defender for IoT device-based licensing not documented

---

## Operational Excellence

### ✅ Compliant
- `azurerm_user_assigned_identity.main` is correctly structured

### ❌ Gaps
- Missing `locals` block — `local.resource_group_name` and `local.tags` are undefined; file fails `terraform validate`
- Missing all variable declarations — `var.location`, `var.tags`, etc. are referenced but never declared
- No outputs defined — no IoT Hub endpoint, event hub-compatible endpoint, or workspace ID exported
- No tags applied to the resource group (missing `local.tags` definition)

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_user_assigned_identity.main` is a zero-overhead identity plane resource

### ❌ Gaps
- No IoT Hub defined — no SKU selection, no message routing, no throughput configuration
- No device provisioning service (`azurerm_iothub_dps`) for fleet-scale device enrollment
- No guidance on IoT Hub tier selection based on message throughput requirements

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Missing `locals` and `variable` blocks | Add complete `locals` and `variable` declarations (location, environment, workload, tags, etc.) | [ ] |
| Critical | No `azurerm_iothub` | Add `azurerm_iothub` with appropriate SKU, retention, and partitions | [ ] |
| Critical | Broken diagnostic setting | Fix `azurerm_monitor_diagnostic_setting.main` once `azurerm_iothub.main` is defined | [ ] |
| High | No Defender for IoT plan | Add `azurerm_security_center_iot_security_solution` or subscription-level IoT Defender plan | [ ] |
| High | No Log Analytics workspace | Add `azurerm_log_analytics_workspace` as telemetry sink | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No Key Vault | Add `azurerm_key_vault` for IoT Hub connection strings and device keys | [ ] |
| Medium | No private endpoint | Add `azurerm_private_endpoint` for IoT Hub to prevent public device traffic | [ ] |
| Low | No outputs | Export IoT Hub hostname, event hub endpoint, and workspace ID | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~21% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern is a stub. The main.tf has only 42 lines and is missing the core IoT Hub resource, all variable declarations, and the `locals` block. It cannot be deployed in its current state.
- Defender for IoT has two distinct deployment models: agentless (OT/ICS network monitoring via sensors) and agent-based (micro-agent on device). The pattern does not specify which model is intended.
- IoT Hub requires careful region selection for data residency; device-to-cloud message routing and Defender sensor placement must align with the IoT deployment geography.
