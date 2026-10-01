# CAF Assessment — devops/app-configuration-feature-flags

**Date:** 2026-10-02
**Score:** ~65%
**Reference:** https://learn.microsoft.com/en-us/azure/azure-app-configuration/overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ⚠️ | Purge protection + soft delete present; no private endpoint |
| Security | ⚠️ | RBAC-only auth; KV secret placeholder not rotated; public network access enabled |
| Cost Optimization | ❌ | No budget alert; Standard SKU cost unmonitored |
| Operational Excellence | ✅ | Diagnostic settings present; UAI attached; KV reference pattern for secrets |
| Performance Efficiency | ⚠️ | Standard SKU configured; public endpoint exposure unnecessary |

---

## Strengths

- `local_auth_enabled = false` — RBAC-only authentication enforced
- Key Vault reference pattern used for secrets (avoids plain-text values)
- Purge protection and soft delete enabled on both App Configuration and Key Vault
- User-assigned managed identity attached
- Diagnostic settings configured

---

## Gaps

- `public_network_access = "Enabled"` — no private endpoint deployed
- Placeholder database password secret stored in Key Vault without rotation lifecycle
- No budget alert for Standard SKU cost
- Key Vault `network_acls` still allows public access (`default_action = "Allow"`)

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| High | Disable public network access | `public_network_access = "Disabled"` on `azurerm_app_configuration` |
| High | Add private endpoint | `azurerm_private_endpoint` with `subresource_names = ["configurationStores"]` |
| High | Implement secret rotation | Replace placeholder value; add `expiration_date` + Key Vault rotation policy on `azurerm_key_vault_secret` |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Low | Harden Key Vault network ACLs | `network_acls { default_action = "Deny", bypass = ["AzureServices"] }` |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
