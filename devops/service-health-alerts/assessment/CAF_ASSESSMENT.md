# CAF Assessment — devops/service-health-alerts

**Date:** 2026-10-02
**Score:** ~32%
**Reference:** https://learn.microsoft.com/en-us/azure/service-health/alerts-activity-log-service-notifications-portal

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Activity log alert not declared; no service health notifications wired |
| Security | ⚠️ | UAI provisioned; `required_version` set |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ⚠️ | LAW deployed; diagnostic intent present; `required_version` set |
| Performance Efficiency | ❌ | No action group; no service health event filters |

---

## Strengths

- User-assigned managed identity provisioned
- Log Analytics Workspace deployed
- `required_version` constraint set
- Diagnostic intent present in configuration

---

## Gaps

- Stub — `azurerm_monitor_activity_log_alert` not declared; reference is broken — **will fail `terraform plan`**
- No action group for alert notifications (email / webhook)
- No service health event type filters (Incident, Maintenance, Informational)
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add activity log alert | `azurerm_monitor_activity_log_alert` with `criteria { category = "ServiceHealth" }` targeting Incident, Maintenance, and Informational event types |
| High | Add action group | `azurerm_monitor_action_group` with `email_receiver` and optionally `webhook_receiver` |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
