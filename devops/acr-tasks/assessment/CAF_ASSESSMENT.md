# CAF Assessment — devops/acr-tasks

**Date:** 2026-10-02
**Score:** ~45%
**Reference:** https://learn.microsoft.com/en-us/azure/container-registry/container-registry-tasks-overview

---

## Pillar Scores

| Pillar | Status | Notes |
|---|---|---|
| Reliability | ❌ | Broken resource references will cause plan failure |
| Security | ⚠️ | `admin_enabled=false` + SystemAssigned MI present; `context_access_token` hardcoded |
| Cost Optimization | ❌ | No budget alert |
| Operational Excellence | ⚠️ | Timer-triggered daily build task present; broken refs break automation |
| Performance Efficiency | ⚠️ | Basic SKU; no private endpoint |

---

## Strengths

- `SystemAssigned` managed identity assigned to registry
- `admin_enabled = false` — password-based auth disabled
- Timer-triggered daily build task configured
- Full CAF tag set applied

---

## Gaps

- Diagnostic setting references `azurerm_container_registry.main` but ACR is declared as `.this` — **will fail `terraform plan`**
- Log Analytics Workspace references wrong resource group (`.main` vs `.this`)
- `context_access_token` contains a hardcoded placeholder value
- No private endpoint
- No budget alert
- Basic SKU does not support private link

---

## Remediation Plan

| Priority | Action | Resource / Setting |
|---|---|---|
| Critical | Fix broken ACR reference in diagnostic setting | Change `azurerm_container_registry.main` → `azurerm_container_registry.this` |
| Critical | Fix broken RG reference in LAW | Change `azurerm_resource_group.main` → `azurerm_resource_group.this` |
| High | Replace hardcoded token | Retrieve `context_access_token` from Azure Key Vault via `azurerm_key_vault_secret` data source |
| High | Add budget alert | `azurerm_consumption_budget_resource_group` with Critical + Warning thresholds |
| Medium | Upgrade to Standard SKU | `sku = "Standard"` (minimum for private endpoint / private link support) |
| Medium | Add private endpoint | `azurerm_private_endpoint` targeting ACR after SKU upgrade |

---

## Revision History

| Date | Author | Notes |
|---|---|---|
| 2026-10-02 | CAF Assessment Bot | Initial assessment |
