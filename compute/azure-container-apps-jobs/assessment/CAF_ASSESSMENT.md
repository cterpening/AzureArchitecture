# CAF Assessment — Azure Container Apps Jobs

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-container-apps-jobs/`
**Source:** https://learn.microsoft.com/en-us/azure/container-apps/jobs
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ✅ Compliant | 4/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 17/28 checks passed (~61%)

---

## Reliability

### ✅ Compliant
- Container App Environment with Log Analytics workspace
- User-assigned managed identity
- Retry and timeout constraints configured on job

### ❌ Gaps
- Single manual trigger only — no event-driven or scheduled trigger
- No VNet injection for Container App Environment
- No availability zone configuration

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- Diagnostic settings on Container App Job
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet injection for Container App Environment (public runtime)
- UAI created but no RBAC role assignments defined
- No Key Vault for secret injection into job container

---

## Cost Optimization

### ✅ Compliant
- Serverless Container Apps Jobs billing (pay-per-execution)
- Manual trigger — no idle compute cost
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Retry policy and timeout configured as code
- Diagnostic settings on job
- All 6 CAF tags present

### ❌ Gaps
- No event/cron trigger — pattern only demonstrates manual execution

---

## Performance Efficiency

### ✅ Compliant
- Serverless execution with configurable parallelism
- Container image from registry (reproducible)

### ❌ Gaps
- `parallelism = 1` — single-threaded execution; no parallel job processing
- No KEDA-based event trigger for queue-driven scale-out
- No VNet injection limits network performance for data-intensive jobs

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No RBAC assignments | Add `azurerm_role_assignment` for UAI to relevant resources (ACR, storage, etc.) |
| Medium | No event trigger | Add KEDA event trigger (e.g. Azure Queue) for event-driven job execution |
| Medium | No VNet injection | Add `infrastructure_subnet_id` to Container App Environment for VNet isolation |
| Low | Parallelism = 1 | Make `parallelism_limit` a variable with a higher default for batch scenarios |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~61% | Initial assessment. Serverless job pattern correct; event trigger and RBAC assignments are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
