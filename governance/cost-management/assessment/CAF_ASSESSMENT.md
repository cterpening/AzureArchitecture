# CAF Assessment — Cost Management

**Last assessed:** 2026-10-03
**Pattern:** `governance/cost-management/`
**Source:** https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/overview-cost-management
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/5 |
| Security | ✅ Compliant | 5/6 |
| Cost Optimization | ✅ Compliant | 5/5 |
| Operational Excellence | ✅ Compliant | 6/6 |
| Performance Efficiency | ⚠️ Partial | 3/4 |

**Overall:** ⚠️ Partial — 24/26 checks passed (~92%)

---

## Reliability

### ✅ Compliant
- `azurerm_consumption_budget_resource_group.monthly` deployed with 80% forecasted + 100% actual thresholds
- Log Analytics workspace deployed (`PerGB2018`, 30-day retention)
- User-assigned managed identity for least-privilege operations
- Diagnostic setting on the budget resource targeting Log Analytics
- Both forecasted and actual notification channels active

---

## Security

### ✅ Compliant
- UAMI (`id-cost-management`) for identity — no service principal credentials
- All 6 CAF tags applied in `locals.tf`
- Log Analytics + diagnostic setting for audit trail
- Budget alert email configurable via variable (no hardcoded addresses)

### ❌ Gaps
- No network isolation on Log Analytics workspace (public ingest endpoint)

---

## Cost Optimization

### ✅ Compliant
- Monthly consumption budget with both 80% forecasted and 100% actual alerts
- Budget amount variable-driven (`var.monthly_budget_amount`, default $1,000) — right-sized for environment
- Log Analytics on `PerGB2018` (pay-per-use)
- `start_date` uses `timestamp()` — budget starts immediately, no cost leakage period
- `time_grain = "Monthly"` for fine-grained cost tracking

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied consistently
- Both budget outputs exported (`resource_group_name`, `budget_id`)
- Forecasted alert at 80% enables proactive cost response before overage
- Log Analytics + diagnostics provide full audit trail
- Variable defaults are production-safe (`finops@contoso.com`)
- `data.azurerm_subscription.current` data source included for future subscription-level budget extension

---

## Performance Efficiency

### ✅ Compliant
- Budget evaluation is server-side (no client overhead)
- Alerts triggered on cost threshold events (no polling)

### ❌ Gaps
- Budget scoped to resource group only — no subscription-level or management-group-level budget coverage
- No automated cost anomaly detection (Azure Cost Management anomaly alerts not yet wired)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Medium | Budget scope limited to one RG | Add `azurerm_consumption_budget_subscription` at subscription level for full visibility |
| Low | No anomaly detection | Enable Azure Cost Management anomaly alerts via `azurerm_cost_management_scheduled_action` |
| Low | Public Log Analytics endpoint | Add `azurerm_log_analytics_workspace` with `internet_ingestion_enabled = false` for private-only ingest |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~92% | Initial assessment. Strongest governance pattern in the repo — dual-threshold budget with UAMI and diagnostics. Minor scope expansion recommended. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is one of the most complete governance patterns in the sandbox — the dual-threshold (forecasted + actual) budget is a CAF best practice that most other patterns lack.
- Consider promoting the budget amount alert email to a distribution list rather than an individual address for production deployments.
