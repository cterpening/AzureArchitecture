# CAF Assessment — Finance Payment Fraud Detection

**Last assessed:** 2026-10-02
**Pattern:** `industry/finance-payment-fraud/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 12/24 total checks passed (~50%)

---

## Reliability

### ✅ Compliant
- `azurerm_eventhub_namespace` with `capacity = 2` provides headroom for ingestion spikes
- `azurerm_stream_analytics_job` with `events_out_of_order_policy = "Adjust"` handles late-arriving events

### ❌ Gaps
- `azurerm_storage_account` uses `account_replication_type = "LRS"` — upgrade to `GRS` or `ZRS` for production fraud workloads
- No secondary region failover for Stream Analytics job
- No `azurerm_eventhub_namespace` zone-redundancy or geo-disaster-recovery pairing (`azurerm_eventhub_namespace_disaster_recovery_config`)

---

## Security

### ✅ Compliant
- `azurerm_key_vault` has `purge_protection_enabled = true`, `soft_delete_retention_days = 90`, and `enable_rbac_authorization = true`
- `azurerm_storage_account` sets `min_tls_version = "TLS1_2"` and `allow_nested_items_to_be_public = false`
- `azurerm_storage_container.fraud_alerts` has `container_access_type = "private"`

### ❌ Gaps
- No private endpoints for Event Hubs namespace, storage account, or Key Vault — all are publicly reachable
- No customer-managed key (`azurerm_key_vault_key`) wired to storage account encryption — required for PCI-DSS workloads
- `azurerm_eventhub_namespace` SKU is `Standard` which lacks IP filtering and private endpoint support; upgrade to `Premium` for financial workloads

---

## Cost Optimization

### ✅ Compliant
- `azurerm_stream_analytics_job` `streaming_units` is parameterised (`var.streaming_units`, default 6) enabling right-sizing

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `azurerm_log_analytics_workspace` retention defaults to 30 days (`var.log_retention_days`); no commitment tier configured
- No auto-pause or scale-down policy for Stream Analytics during off-peak hours

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.stream_analytics` captures `Execution`, `Authoring`, and `AllMetrics`
- `azurerm_log_analytics_workspace` deployed with configurable `retention_in_days`
- Consistent tagging strategy (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification = "Confidential"`)
- Input variables validated with `condition` blocks (project_name regex, environment enum)

### ❌ Gaps
- No `azurerm_monitor_metric_alert` for fraud output volume drop or Stream Analytics SU utilisation threshold

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_eventhub.transactions` configured with `partition_count = 8` supporting parallel consumer scaling
- `azurerm_stream_analytics_job` compatibility level `1.2` and tumbling-window query with efficient GROUP BY

### ❌ Gaps
- No autoscale configuration for streaming units
- No Azure Machine Learning or Cognitive Services integration for ML-based fraud scoring beyond rule-based windowing

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No private endpoints | Add private endpoints for Event Hubs, Key Vault, and storage account | [ ] |
| High | No CMK encryption | Add `azurerm_key_vault_key` and wire to `azurerm_storage_account.customer_managed_key` | [ ] |
| High | Storage replication | Change `account_replication_type` from `LRS` to `GRS` or `ZRS` | [ ] |
| Medium | Event Hubs SKU | Upgrade `azurerm_eventhub_namespace` to `Premium` SKU for VNet integration and private endpoints | [ ] |
| Medium | No fraud-output alert | Add `azurerm_monitor_metric_alert` on Stream Analytics output event count | [ ] |
| Medium | No geo-DR for Event Hubs | Add `azurerm_eventhub_namespace_disaster_recovery_config` | [ ] |
| Low | Log Analytics retention | Configure commitment tier or increase retention for regulatory compliance | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

Pattern deploys a real-time fraud detection pipeline: Event Hubs → Stream Analytics (velocity check tumbling window) → storage fraud-alerts container. Key Vault is present but not wired for CMK. For PCI-DSS compliance, private endpoints and CMK are mandatory gaps. The `DataClassification = "Confidential"` tag is already set — ensure downstream data stores honour this classification.
