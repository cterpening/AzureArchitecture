# CAF Assessment — SWIFT on Azure

**Last assessed:** 2026-10-02
**Pattern:** `industry/swift-on-azure/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ✅ Compliant | 5/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 16/24 total checks passed (~67%)

---

## Reliability

### ✅ Compliant
- `azurerm_servicebus_namespace` uses `sku = "Premium"` with `capacity = 1` — Premium tier supports geo-disaster recovery and VNet integration
- `azurerm_servicebus_queue` (inbound and outbound) has `requires_duplicate_detection = true` and `max_delivery_count = 3` — prevents duplicate SWIFT message processing
- `azurerm_key_vault` with `purge_protection_enabled = true` ensures HSM-backed key continuity

### ❌ Gaps
- No `azurerm_servicebus_namespace_disaster_recovery_config` for geo-replication of SWIFT message queues
- No secondary region deployment; single-region architecture for a financial messaging platform is a SWIFT CSP risk
- `azurerm_dedicated_hardware_security_module` has no HA pair; single HSM is a SPOF for key operations

---

## Security

### ✅ Compliant
- `azurerm_dedicated_hardware_security_module` (payShield10K LMK1 CPS60) deployed — HSM required by SWIFT CSCF v2024
- `azurerm_network_security_group.swift` has explicit `DenyAllInbound` at priority 4096 and restricts inbound to port 443 from `VirtualNetwork`
- NSG associated with messaging subnet via `azurerm_subnet_network_security_group_association.messaging`
- `azurerm_key_vault` uses `sku_name = "premium"`, `purge_protection_enabled = true`, `enable_rbac_authorization = true`
- Isolated VNet (`vnet-swift-*`) with separate messaging and HSM subnets enforces network segmentation

### ❌ Gaps
- No private endpoint for Service Bus namespace — despite Premium SKU supporting it, no `azurerm_private_endpoint` is defined

---

## Cost Optimization

### ✅ Compliant
- `azurerm_log_analytics_workspace` retention defaults to 90 days — appropriate for SWIFT audit requirements without over-retention

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `azurerm_dedicated_hardware_security_module` (payShield10K) is a high-cost dedicated resource; no utilisation monitoring or right-sizing guidance
- `azurerm_servicebus_namespace` capacity (`capacity = 1`) not parameterised for workload scaling

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.sb_diag` captures `OperationalLogs` and `AllMetrics` for Service Bus
- `azurerm_log_analytics_workspace` deployed with configurable `retention_in_days` (default 90)
- Consistent tagging: `DataClassification = "Confidential"` across all resources
- Input variables validated (`project_name` regex, `environment` enum)

### ❌ Gaps
- No `azurerm_monitor_metric_alert` for dead-letter queue depth or message processing latency — critical for SWIFT SLA compliance

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_servicebus_namespace` Premium SKU provides dedicated capacity (1 messaging unit) with predictable latency
- Separate inbound/outbound queues (`swift-inbound`, `swift-outbound`) decouple receive and send pipelines
- `azurerm_dedicated_hardware_security_module` provides hardware-accelerated cryptographic operations

### ❌ Gaps
- `lock_duration = "PT5M"` on both queues may be too long for high-frequency SWIFT GPI payments; parameterise for tuning

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No Service Bus private endpoint | Add `azurerm_private_endpoint` for `azurerm_servicebus_namespace.main` | [ ] |
| High | No geo-DR for Service Bus | Add `azurerm_servicebus_namespace_disaster_recovery_config` paired to secondary region | [ ] |
| High | Single HSM | Document HA HSM strategy; add second HSM unit or use Azure Key Vault Managed HSM as alternative | [ ] |
| Medium | No dead-letter alerts | Add `azurerm_monitor_metric_alert` for dead-letter queue depth > 0 | [ ] |
| Medium | Single-region architecture | Add secondary region VNet, Service Bus, and Key Vault for SWIFT CSP compliance | [ ] |
| Low | Queue lock_duration | Parameterise `lock_duration` on inbound/outbound queues for GPI tuning | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~67% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

SWIFT on Azure is subject to the SWIFT Customer Security Controls Framework (CSCF). The dedicated HSM (`azurerm_dedicated_hardware_security_module`, payShield10K) requires pre-approved quota in the target region (eastus, westus, westeurope only). Network isolation is strong: isolated VNet, NSG with DenyAll default, and HSM on a dedicated `/28` subnet. The primary remaining CSCF risk is single-region deployment — SWIFT mandates business continuity planning including geographic failover. The `DataClassification = "Confidential"` tag is correctly applied to all resources.
