# CAF Assessment — devops/acr-premium

**Date:** 2026-10-02
**Score:** ~21%
**Reference:** https://learn.microsoft.com/en-us/azure/container-registry/container-registry-skus

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | No ACR resource, no geo-replication, no redundancy |
| Security | ❌ | No ACR identity, no admin disabled config, no diagnostics |
| Cost Optimization | ❌ | No budget alert; no resource to optimize |
| Operational Excellence | ❌ | Near-empty stub; only RG declared |
| Performance Efficiency | ❌ | No ACR SKU selected; no quarantine or task config |

---

## Strengths

- `required_version >= 1.3.0` pinned in Terraform configuration
- Resource group deployed with full CAF tag set

---

## Gaps

- Near-empty stub — only the resource group is declared
- `azurerm_container_registry` resource is entirely absent
- No managed identity configured
- No diagnostic settings or Log Analytics Workspace reference
- No geo-replication blocks
- No quarantine policy
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Add ACR resource (Premium SKU) | `azurerm_container_registry` — `sku = "Premium"`, `admin_enabled = false`, `identity { type = "SystemAssigned" }` |
| Critical | Add geo-replication block | `georeplications { location = var.secondary_location, zone_redundancy_enabled = true }` |
| Critical | Add quarantine policy | `quarantine_policy { enabled = true }` |
| High | Add diagnostic settings | `azurerm_monitor_diagnostic_setting` targeting ACR; send to LAW |
| High | Provision Log Analytics Workspace | `azurerm_log_analytics_workspace` in same RG |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
