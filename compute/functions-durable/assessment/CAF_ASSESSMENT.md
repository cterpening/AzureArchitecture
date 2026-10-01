# CAF Assessment — Functions Durable

**Last assessed:** 2026-10-02
**Pattern:** `compute/functions-durable/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-functions/durable/durable-functions-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ✅ Compliant | 5/6 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 21/31 checks passed (~68%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on Function App
- Dual telemetry (Application Insights + Log Analytics)
- HTTPS-only enforcement
- Durable task hub configuration for orchestration

### ❌ Gaps
- Storage accessed via primary access key (not managed identity)
- No VNet integration (Consumption Y1 tier limitation)
- No availability zone configuration

---

## Security

### ✅ Compliant
- System-assigned managed identity on Function App
- HTTPS-only enforcement
- Dual telemetry (Application Insights + Log Analytics)
- All 6 mandatory CAF tags present

### ❌ Gaps
- Storage account accessed via primary access key — managed identity preferred
- No VNet integration (Consumption tier limitation — requires Premium plan for VNet)
- No Key Vault for application secrets
- No function app access restriction (public endpoint)

---

## Cost Optimization

### ✅ Compliant
- Consumption Y1 dynamic scaling — pay-per-execution
- Scale-to-zero when no functions running
- Application Insights and Log Analytics standard pricing
- Python 3.11 runtime (efficient execution)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Dual telemetry to Application Insights and Log Analytics
- Durable task hub configuration documented in app settings
- System-assigned identity
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for function execution failures or timeouts

---

## Performance Efficiency

### ✅ Compliant
- Consumption Y1 scales dynamically to demand
- Python 3.11 for efficient execution
- Application Insights for latency monitoring

### ❌ Gaps
- Storage access via key adds I/O overhead vs managed identity
- No Premium plan for predictable cold start behavior

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Storage key auth | Add `azurerm_role_assignment` (Storage Blob Data Contributor + Storage Queue Data Contributor) for Function App system identity; use `AzureWebJobsStorage__accountName` instead of connection string |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Key Vault | Add `azurerm_key_vault` + Key Vault reference for application secrets |
| Low | No failure alert | Add `azurerm_monitor_metric_alert` for function execution failures |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~68% | Initial assessment. Excellent observability posture; storage key auth and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Managed identity storage auth for Durable Functions requires both `Storage Blob Data Contributor` AND `Storage Queue Data Contributor` RBAC roles — the task hub uses both queues and blobs.
- Use `AzureWebJobsStorage__accountName = storage_account.name` (double underscore) instead of connection string to enable managed identity auth.
- Consumption plan VNet integration is not supported — upgrade to Elastic Premium if VNet isolation is required.
