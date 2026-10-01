# CAF Assessment — Container Apps Jobs

**Last assessed:** 2026-10-02
**Pattern:** `compute/container-apps-jobs/`
**Source:** https://learn.microsoft.com/en-us/azure/container-apps/jobs
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/7 |
| Cost Optimization | ✅ Compliant | 5/6 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 23/32 checks passed (~72%)

---

## Reliability

### ✅ Compliant
- Dual trigger architecture (Cron-scheduled + KEDA queue-driven scale-to-zero)
- System-assigned managed identity with Storage Blob Data Contributor RBAC
- Configurable parallelism and retries
- Diagnostic settings on scheduled job

### ❌ Gaps
- Event job uses storage connection string reference instead of pure managed identity for KEDA trigger metadata
- No private endpoint for Storage
- No VNet injection for Container App Environment

---

## Security

### ✅ Compliant
- System-assigned managed identity with Storage Blob Data Contributor RBAC
- Diagnostic settings on scheduled job
- All 6 mandatory CAF tags present

### ❌ Gaps
- KEDA trigger uses storage connection string — should use managed identity
- No private endpoint for Storage
- No VNet injection for Container App Environment
- Event-driven job diagnostic settings absent (only scheduled job monitored)

---

## Cost Optimization

### ✅ Compliant
- Scale-to-zero on event-driven job (no idle cost)
- Cron job runs only on schedule
- Standard LRS storage (appropriate)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Dual trigger architecture as code (reproducible)
- Retry policy and configurable parallelism
- RBAC role assignment explicitly defined
- All 6 CAF tags present

### ❌ Gaps
- No diagnostic settings on event-driven job

---

## Performance Efficiency

### ✅ Compliant
- KEDA queue-driven scale-to-zero for event-driven efficiency
- Cron schedule for predictable periodic workloads
- Configurable parallelism for batch-style execution

### ❌ Gaps
- Connection string for KEDA trigger — managed identity preferred for latency and security
- No VNet injection

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | KEDA connection string | Replace storage connection string with managed identity auth in KEDA trigger metadata: use `accountName` + `clientId` instead of `connection` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | Event job diagnostics | Add `azurerm_monitor_diagnostic_setting` for event-driven Container App Job |
| Medium | No VNet injection | Add `infrastructure_subnet_id` to Container App Environment |
| Low | No Storage PE | Add `azurerm_private_endpoint` for Storage after VNet injection |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~72% | Initial assessment. Dual trigger architecture is excellent; KEDA connection string and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
