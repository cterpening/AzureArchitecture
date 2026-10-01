# CAF Assessment — Healthcare APIs — FHIR

**Last assessed:** 2026-10-02
**Pattern:** `industry/healthcare-apis-fhir/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 4/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 13/24 total checks passed (~54%)

---

## Reliability

### ✅ Compliant
- `azurerm_healthcare_fhir_service` with `kind = "fhir-R4"` backed by Azure Health Data Services — managed platform SLA
- `azurerm_storage_account.fhir_export` provides durable FHIR bulk export target; container access is private

### ❌ Gaps
- `azurerm_storage_account.fhir_export` uses `account_replication_type = "LRS"` — PHI data should use `GRS` or `ZRS`
- No secondary FHIR service or region failover configuration for the `azurerm_healthcare_workspace`
- No `azurerm_backup_*` resources or soft-delete policy beyond Key Vault for FHIR data recovery

---

## Security

### ✅ Compliant
- `azurerm_key_vault` uses `sku_name = "premium"` with `purge_protection_enabled = true` and `enable_rbac_authorization = true`
- `azurerm_healthcare_fhir_service` has `authentication` block with tenant authority and correct audience — enforces Azure AD auth
- `azurerm_healthcare_fhir_service` and `azurerm_healthcare_dicom_service` both have `identity { type = "SystemAssigned" }`
- `azurerm_role_assignment.fhir_storage_contributor` grants `Storage Blob Data Contributor` via managed identity — no shared keys

### ❌ Gaps
- No private endpoints for FHIR service, DICOM service, storage account, or Key Vault — all PHI paths are publicly reachable
- No customer-managed key wired to `azurerm_key_vault_key` for FHIR workspace or storage encryption — required for HIPAA compliance

---

## Cost Optimization

### ✅ Compliant
- `azurerm_log_analytics_workspace` retention defaults to 90 days (`var.log_retention_days`) — appropriate for audit requirements

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- No lifecycle policy on `azurerm_storage_account.fhir_export` to tier bulk export blobs to Cool/Archive
- No FHIR service capacity right-sizing assessment; scale unit not configurable in current variables

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.fhir_diag` captures `AuditLogs` and `AllMetrics` — required for HIPAA audit trails
- `azurerm_log_analytics_workspace` deployed with environment-tagged retention
- Comprehensive tagging: `DataClassification = "PHI"` propagated to all resources via `local.common_tags`
- Input variables validated (`project_name` regex, `environment` enum)

### ❌ Gaps
- No diagnostic setting for `azurerm_healthcare_dicom_service` — DICOM access logs not captured
- No `azurerm_monitor_metric_alert` for FHIR service latency or error rate

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_healthcare_fhir_service` is a managed service with platform-level auto-scaling
- RBAC-based storage assignment supports parallel bulk export without credential bottlenecks

### ❌ Gaps
- No `azurerm_search_service` or equivalent for FHIR resource indexing — complex FHIR queries will be slow without external index
- No DICOM service scaling configuration; single instance may become a bottleneck for imaging workflows

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No private endpoints | Add private endpoints for FHIR workspace, Key Vault, and storage account | [ ] |
| High | No CMK encryption | Add `azurerm_key_vault_key` and configure CMK for healthcare workspace and storage — required for HIPAA | [ ] |
| High | Storage replication | Change `account_replication_type` from `LRS` to `GRS` for PHI data | [ ] |
| Medium | DICOM diagnostic setting | Add `azurerm_monitor_diagnostic_setting` targeting `azurerm_healthcare_dicom_service` | [ ] |
| Medium | No FHIR alerts | Add `azurerm_monitor_metric_alert` for FHIR latency and availability | [ ] |
| Medium | No storage lifecycle | Add `azurerm_storage_management_policy` to tier FHIR export blobs to Cool after 30 days | [ ] |
| Low | No FHIR search index | Evaluate adding Azure API for FHIR search index or external indexing pipeline | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~54% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

`DataClassification = "PHI"` is set — this pattern is subject to HIPAA/HITECH. Private endpoints and CMK are non-negotiable for production. The Key Vault uses the `premium` SKU (HSM-backed keys) which is correct for PHI. The DICOM service (`azurerm_healthcare_dicom_service`) shares the same workspace but has no diagnostic setting — add before any production deployment. FHIR bulk export RBAC assignment via managed identity is the correct pattern (no shared keys).
