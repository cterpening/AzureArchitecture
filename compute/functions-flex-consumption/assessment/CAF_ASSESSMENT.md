# CAF Assessment — Functions Flex Consumption

**Last assessed:** 2026-10-02
**Pattern:** `compute/functions-flex-consumption/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-functions/flex-consumption-plan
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
- FC1 Flex Consumption elastic scaling

### ❌ Gaps
- Storage uses account keys (not managed identity)
- No VNet trigger subnet attached (VNet integration not configured)
- No availability zone configuration

---

## Security

### ✅ Compliant
- System-assigned managed identity on Function App
- Storage TLS 1.2 enforced
- HTTPS-only enforcement (inferred via FC1 defaults)
- All 6 mandatory CAF tags present

### ❌ Gaps
- Storage account accessed via account keys — managed identity preferred
- No VNet integration configured
- No Key Vault for application secrets
- No function app access restriction

---

## Cost Optimization

### ✅ Compliant
- FC1 Flex Consumption: pay-per-execution with per-instance memory billing
- Scale-to-zero when idle
- Application Insights standard pricing
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Application Insights integrated for runtime telemetry
- System-assigned managed identity
- Diagnostic settings on Function App
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for function execution failures

---

## Performance Efficiency

### ✅ Compliant
- FC1 Flex Consumption provides faster cold starts vs Consumption Y1
- Per-instance memory billing (more granular than Consumption)
- Application Insights for latency monitoring

### ❌ Gaps
- No VNet trigger subnet — event triggers from VNet-private resources not supported
- Storage key auth adds I/O overhead vs managed identity

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Storage key auth | Add RBAC role assignments (Storage Blob Data Contributor + Queue Data Contributor) for Function App identity; use `AzureWebJobsStorage__accountName` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No VNet integration | Add `azurerm_virtual_network`, subnet with delegation (`Microsoft.App/environments`), and `virtual_network_subnet_id` on Function App |
| Medium | No Key Vault | Add `azurerm_key_vault` + Key Vault reference for application settings |
| Low | No failure alert | Add `azurerm_monitor_metric_alert` for function execution failures |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~68% | Initial assessment. FC1 Flex Consumption is the modern Functions SKU; storage auth and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Flex Consumption (FC1) is the recommended modern Functions plan — it provides faster cold starts and more granular billing than Consumption Y1.
- Storage managed identity auth uses the same approach as `compute/functions-durable` — both patterns should be updated together.
- FC1 supports VNet integration natively — this is a significant advantage over Consumption Y1.
