# CAF Assessment — devops/container-registry-geo-replication

**Date:** 2026-10-02
**Score:** ~73%
**Reference:** https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ✅ | Dynamic geo-replication loop with zone redundancy; Premium SKU |
| Security | ⚠️ | CMK encryption with RSA-2048; deployer role overly broad; no content trust |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ✅ | Diagnostic settings with three targeted categories; `admin_enabled = false` |
| Performance Efficiency | ✅ | UAI-only auth; geo-replication loop; zone redundancy enabled |

---

## Strengths

- CMK encryption using RSA-2048 Key Vault key — strongest encryption pattern in the group
- Dynamic geo-replication loop with `zone_redundancy_enabled = true`
- `admin_enabled = false` with UAI-only authentication
- Diagnostic settings configured with three targeted log categories
- Full CAF tag set applied

---

## Gaps

- Variable gates `public_network_access_enabled` but no `azurerm_private_endpoint` resource is deployed when set to `false`
- Deployer Key Vault role is `Key Vault Crypto Officer` — overly broad; `Crypto User` is sufficient
- No content trust policy enabled
- No budget alert

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| High | Add private endpoint | Deploy `azurerm_private_endpoint` (subresource `registry`) when `public_network_access_enabled = false` |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Reduce deployer KV role | Change role assignment from `Key Vault Crypto Officer` to `Key Vault Crypto User` (least privilege) |
| Low | Enable quarantine policy | `quarantine_policy_enabled = true` on `azurerm_container_registry` |
| Low | Enable content trust | `trust_policy { enabled = true }` on `azurerm_container_registry` (Premium SKU only) |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
