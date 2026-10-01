# CAF Assessment — Functions Premium Event-Driven

**Last assessed:** 2026-10-02
**Pattern:** `compute/functions-premium-event-driven/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-functions/functions-premium-plan
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/6 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 4/6 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ✅ Compliant | 6/7 |

**Overall:** ⚠️ Partial — 26/34 checks passed (~76%)

---

## Reliability

### ✅ Compliant
- EP1 Elastic Premium: no cold starts, VNet integration, burst scaling
- Regional VNet integration enabled (dedicated subnet)
- Service Bus Data Receiver RBAC (passwordless trigger)
- Diagnostic settings (FunctionAppLogs + metrics) to Log Analytics

### ❌ Gaps
- Storage account runtime connection uses primary access key

---

## Security

### ✅ Compliant
- System-assigned managed identity on Function App
- Service Bus Data Receiver RBAC (no connection string in app settings)
- Passwordless Service Bus trigger via `ServiceBusConnection__fullyQualifiedNamespace` + MSI
- Regional VNet integration (outbound traffic via VNet)
- Diagnostic settings to Log Analytics and Application Insights
- All 6 mandatory CAF tags present

### ❌ Gaps
- Storage account runtime connection uses primary access key — should use managed identity
- No private endpoint for Service Bus (VNet integrated but SB still public)
- No Key Vault for application secrets
- No inbound access restriction on Function App (public HTTPS endpoint)

---

## Cost Optimization

### ✅ Compliant
- EP1 Elastic Premium: scales from minimum to maximum instances
- Pre-warmed instances eliminate cold start overhead
- Log Analytics on PerGB2018
- Standard Service Bus SKU

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No maximum instance count limit (unbounded scale-out risk)

---

## Operational Excellence

### ✅ Compliant
- Passwordless Service Bus trigger is a reference implementation
- Diagnostic settings on both Function App logs and metrics
- Application Insights for runtime telemetry
- VNet subnet delegation as code
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for function execution failures or SB queue depth

---

## Performance Efficiency

### ✅ Compliant
- EP1 pre-warmed instances eliminate cold start latency
- VNet integration enables private Service Bus access without public internet
- Elastic scaling for burst event-driven workloads
- Service Bus for reliable buffering under load

### ❌ Gaps
- Storage key auth adds latency vs managed identity
- No Service Bus private endpoint — trigger traverses public network despite VNet integration

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Storage key auth | Replace `AzureWebJobsStorage` connection string with managed identity: add Storage Blob + Queue RBAC roles; use `AzureWebJobsStorage__accountName` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Service Bus PE | Add `azurerm_private_endpoint` for Service Bus namespace + private DNS zone link to Function App VNet |
| Medium | No Key Vault | Add `azurerm_key_vault` + Key Vault references for application secrets |
| Low | No scale limit | Add `maximum_elastic_worker_count` variable to bound scale-out cost |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~76% | Initial assessment. Passwordless Service Bus trigger and VNet integration are reference implementations; storage auth and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The passwordless Service Bus trigger using `ServiceBusConnection__fullyQualifiedNamespace` + MSI role assignment is the recommended pattern — should be adopted by all Service Bus–triggered Functions.
- This is the highest-scoring Functions pattern in the repo — use it as the production reference for event-driven Functions.
