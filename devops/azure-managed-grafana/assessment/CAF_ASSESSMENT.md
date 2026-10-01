# CAF Assessment — devops/azure-managed-grafana

**Date:** 2026-10-02
**Score:** ~40%
**Reference:** https://learn.microsoft.com/en-us/azure/managed-grafana/overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Broken references will cause plan failure |
| Security | ⚠️ | SystemAssigned MI present; public network access enabled; API key enabled |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ❌ | Diagnostic setting + LAW reference `.main` — broken |
| Performance Efficiency | ⚠️ | Monitor Workspace linked; `deterministic_outbound_ip` enabled |

---

## Strengths

- `SystemAssigned` managed identity configured
- Azure Monitor Workspace linked to Grafana instance
- `deterministic_outbound_ip` enabled for IP allowlisting
- Full CAF tag set applied

---

## Gaps

- Diagnostic setting references `azurerm_monitor_workspace.main` — **broken, will fail `terraform plan`**
- LAW references `azurerm_resource_group.main` — **broken, will fail `terraform plan`**
- `public_network_access_enabled = true` — Grafana instance is publicly accessible
- `api_key_enabled = true` without any rotation policy or expiry lifecycle
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Fix diagnostic setting reference | Change `.main` → `.this` on Monitor Workspace and resource group references |
| Critical | Fix LAW resource group reference | Change `azurerm_resource_group.main` → `azurerm_resource_group.this` |
| High | Disable public network access | `public_network_access_enabled = false` on `azurerm_dashboard_grafana` |
| High | Add private endpoint | `azurerm_private_endpoint` targeting Grafana instance |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Low | Disable API key auth | `api_key_enabled = false`; use `SystemAssigned` managed identity for data source auth |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
