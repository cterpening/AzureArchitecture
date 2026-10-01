# CAF Assessment — IoT Hub Architecture

**Last assessed:** 2026-10-02
**Pattern:** `industry/iot-hub-architecture/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 5/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 16/24 total checks passed (~67%)

---

## Reliability

### ✅ Compliant
- `azurerm_iothub` has `fallback_route` ensuring unmatched device messages always reach the built-in endpoint
- `azurerm_iothub_dps` with `allocation_policy = "Hashed"` distributes devices evenly across linked hubs
- `azurerm_storage_management_policy` tiers telemetry blobs (Cool after 30d, Archive after 90d, Delete after 365d) — prevents unbounded storage growth

### ❌ Gaps
- `azurerm_storage_account.main` uses `account_replication_type = "LRS"` — upgrade to `ZRS` or `GRS` for cold-path telemetry archive
- No IoT Hub geo-redundancy or secondary hub; single hub is a potential SPOF

---

## Security

### ✅ Compliant
- `azurerm_key_vault` has `purge_protection_enabled = true`, `soft_delete_retention_days = 90`, `enable_rbac_authorization = true`
- Diagnostic settings on Key Vault capture `AuditEvent` and `AzurePolicyEvaluationDetails`
- `azurerm_storage_account.main` sets `min_tls_version = "TLS1_2"`; containers are `private`

### ❌ Gaps
- `azurerm_key_vault` `network_acls.default_action = "Allow"` — should be `"Deny"` with private endpoint or selected VNet rules
- No private endpoints for IoT Hub, Event Hubs namespace, or storage account
- No customer-managed key encryption for storage account or Cosmos DB

---

## Cost Optimization

### ✅ Compliant
- `azurerm_stream_analytics_job` streaming units parameterised via `var.streaming_units`; `azurerm_storage_management_policy` avoids unbounded hot-tier costs

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `azurerm_iothub` capacity and SKU are parameterised but no auto-scale guidance documented
- `azurerm_log_analytics_workspace` on `PerGB2018` with no commitment tier configured

---

## Operational Excellence

### ✅ Compliant
- `azurerm_application_insights` workspace-based, linked to Log Analytics
- `azurerm_monitor_action_group` defined and wired to all metric alerts
- Four `azurerm_monitor_metric_alert` rules: IoT Hub connection failures, Stream Analytics input events, Stream Analytics errors (Sev 1), and Event Hubs throttled requests
- Diagnostic settings cover IoT Hub (11 log categories), Key Vault, storage blob service, and Stream Analytics
- Consistent `local.common_tags` across all resources in all `.tf` files

### ❌ Gaps
- _(none — all 5 checks pass)_

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_iothub` message routing fans telemetry and twin-change events to Event Hubs endpoint, decoupling ingestion from processing
- `azurerm_eventhub` partition count parameterised for parallel consumer scaling
- `azurerm_stream_analytics_job` with configurable streaming units for throughput scaling
- Azure Functions (`functions.tf`) provides event-driven scale-to-zero processing

### ❌ Gaps
- _(none — all 4 checks pass)_

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Key Vault public access | Change `network_acls.default_action` to `"Deny"` and add private endpoint | [ ] |
| High | No private endpoints | Add private endpoints for IoT Hub, Event Hubs namespace, and storage account | [ ] |
| High | Storage replication | Change `account_replication_type` from `LRS` to `ZRS` or `GRS` | [ ] |
| Medium | No CMK encryption | Add `azurerm_key_vault_key` and wire to storage and Cosmos DB CMK configuration | [ ] |
| Medium | Single IoT Hub | Document failover strategy; consider manual failover configuration or secondary hub | [ ] |
| Low | Log Analytics commitment tier | Evaluate commitment tier pricing vs. PerGB2018 for expected ingestion volume | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~67% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

Full multi-file implementation across 14 `.tf` files. `main.tf` contains only provider/version config; resources are split by concern (IoT Hub + DPS, Event Hubs, storage, Cosmos DB, Stream Analytics, Functions, Key Vault, monitoring, RBAC). The monitoring implementation is particularly strong: 4 metric alerts with action group wiring, Application Insights, and comprehensive diagnostic categories on IoT Hub. The primary remaining risk is network isolation — no private endpoints are defined anywhere in the pattern.
