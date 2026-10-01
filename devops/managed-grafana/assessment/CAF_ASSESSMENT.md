# CAF Assessment — devops/managed-grafana

**Date:** 2026-10-02
**Score:** ~62%
**Reference:** https://learn.microsoft.com/en-us/azure/managed-grafana/overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ⚠️ | Monitor Workspace linked; no private endpoint |
| Security | ⚠️ | SystemAssigned MI + precise RBAC; public network access enabled; API key enabled |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ✅ | Variable validations (name regex + length); full outputs block; deterministic outbound IP |
| Performance Efficiency | ✅ | Monitor Workspace linked; two precise RBAC role assignments |

---

## Strengths

- `SystemAssigned` managed identity with two precisely-scoped RBAC role assignments
- Variable validations enforce name regex and length constraints
- Full `outputs` block exported for downstream consumers
- Azure Monitor Workspace linked to Grafana instance
- `deterministic_outbound_ip` enabled for IP allowlisting

---

## Gaps

- `public_network_access_enabled = true` — no private endpoint deployed
- `api_key_enabled = true` without rotation lifecycle or expiry
- `resource_suffix` variable declared but overridden by `random_string` — redundant declaration
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| High | Disable public network access | `public_network_access_enabled = false` on `azurerm_dashboard_grafana` |
| High | Add private endpoint | `azurerm_private_endpoint` targeting Grafana instance |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Low | Disable API key authentication | `api_key_enabled = false`; use managed identity for data source authentication |
| Low | Remove redundant variable | Remove `resource_suffix` variable — it is overridden by `random_string` and serves no purpose |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
