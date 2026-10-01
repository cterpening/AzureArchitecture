# CAF Assessment — Azure Advisor Alerting

**Last assessed:** 2026-10-03
**Pattern:** `governance/azure-advisor/`
**Source:** https://learn.microsoft.com/en-us/azure/advisor/advisor-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ⚠️ Partial | 4/6 |
| Cost Optimization | ✅ Compliant | 4/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 19/27 checks passed (~70%)

---

## Reliability

### ✅ Compliant
- Log Analytics workspace deployed (`PerGB2018`, 30-day retention)
- Monitor action group with email receiver for Advisor alerts
- Activity log alert on `Recommendation` category covering resource group scope

### ❌ Gaps
- No budget alert — Advisor cost recommendations are surfaced but not enforced
- No multi-region or backup configuration for the monitoring infrastructure
- Activity log alert scope limited to resource group; subscription-level Advisor recommendations not captured

---

## Security

### ✅ Compliant
- User-assigned managed identity provisioned (`id-azure-advisor`)
- All 6 CAF tags applied in `locals.tf`
- Diagnostic setting targeting Advisor resource with `allLogs` + `AllMetrics`
- Monitor action group uses named email receiver (no plain credentials)

### ❌ Gaps
- `azurerm_resource_group.main` referenced in `main.tf` but `azurerm_resource_group.this` declared in `locals.tf` — naming inconsistency may cause runtime failure; UAMI depends on `.main` which does not exist
- No NSG or private endpoint on the Log Analytics workspace (public ingest endpoint)
- No Key Vault for alert webhook secrets

---

## Cost Optimization

### ✅ Compliant
- Log Analytics on `PerGB2018` (pay-per-use)
- Single action group shared across alerts (no duplicate resources)
- Activity log alerts have no ingestion cost beyond storage
- `default = "dev"` environment variable avoids accidental prod-scale deployment

### ❌ Gaps
- No consumption budget on the resource group itself

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags present and consistently applied
- Log Analytics workspace captures Advisor diagnostic logs
- Action group provides immediate email notification
- Outputs expose resource IDs for downstream reference
- Variable defaults documented

### ❌ Gaps
- `azurerm_resource_group.main` vs `.this` naming inconsistency — pattern will fail `terraform plan` unless resolved

---

## Performance Efficiency

### ✅ Compliant
- Activity log alert is event-driven (no polling overhead)
- Log Analytics on `PerGB2018` scales with ingestion volume

### ❌ Gaps
- No metric alert on Advisor recommendation count trends
- No automation runbook to auto-remediate low-severity Advisor recommendations
- No alert throttling / deduplication configured on the action group

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | `azurerm_resource_group.main` does not exist — UAMI and diag setting will fail | Rename references to `azurerm_resource_group.this` in `main.tf` |
| Medium | Activity log alert scope too narrow | Change `scopes` to `[data.azurerm_subscription.current.id]` to capture all Advisor recommendations |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group.main` with 80%/100% thresholds |
| Low | No Key Vault for webhook secrets | Add `azurerm_key_vault` if webhook receivers are added later |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~70% | Initial assessment. Core alerting posture sound; resource naming inconsistency is the primary blocker. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The UAMI (`azurerm_user_assigned_identity.main`) references `azurerm_resource_group.main.name` but the RG resource is declared as `azurerm_resource_group.this` — this must be fixed before `terraform apply`.
- For production use, replace the activity log alert `scopes` with the subscription ID to catch Advisor recommendations across all resource groups.
