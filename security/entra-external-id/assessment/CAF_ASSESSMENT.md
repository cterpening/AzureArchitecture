# CAF Assessment — Entra External ID

**Last assessed:** 2026-10-02
**Pattern:** `security/entra-external-id/`
**Source:** https://learn.microsoft.com/en-us/entra/external-id/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 11/24 total checks passed (~46%)

---

## Reliability

### ✅ Compliant
- `azurerm_aadb2c_directory.this` provisioned with `sku_name = "PremiumP1"` — P1 supports conditional access, custom domains, and higher SLA
- `data_residency_location = "United States"` explicitly set — data residency is a compliance requirement for identity workloads

### ❌ Gaps
- Broken resource references: `azurerm_user_assigned_identity.main`, `azurerm_log_analytics_workspace.main`, and `azurerm_monitor_diagnostic_setting.main` all reference `azurerm_resource_group.main` but only `azurerm_resource_group.this` is declared — file fails `terraform validate`
- No custom domain or branded sign-in experience configured — default `.onmicrosoft.com` domain reduces user trust
- No monitoring alert on B2C tenant health or authentication failure rate

---

## Security

### ✅ Compliant
- `azurerm_aadb2c_directory.this` uses `sku_name = "PremiumP1"` which enables conditional access policies for external identities
- `azurerm_user_assigned_identity.main` defined for managed identity pattern
- `DataClassification = "Confidential"` applied to all resources

### ❌ Gaps
- No `azurerm_key_vault` — B2C application secrets, token signing certificates, and encryption keys have no secure store
- No conditional access policy or Identity Protection configuration (requires `azuread` provider with B2C tenant context)
- `azurerm_monitor_diagnostic_setting.main` references `azurerm_aadb2c_directory.main` — broken reference (declared as `.this`); B2C audit logs not reaching Log Analytics

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` (consumption-based) SKU

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- B2C Premium P1 ($0.00325/MAU beyond free tier 50,000 MAUs) costs scale with user growth; no MAU forecast or budget alert configured
- Log Analytics retention is 30 days — insufficient for identity audit compliance (many regulations require 90–365 days)

---

## Operational Excellence

### ✅ Compliant
- Tag schema includes `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- Variable inputs for B2C domain name, display name, and country code enable reuse across tenants
- Terraform provider pinned to `~> 3.0`

### ❌ Gaps
- Broken `.main` vs `.this` resource references prevent `terraform validate` from passing
- No outputs defined — B2C tenant ID, directory name, and workspace ID should be exported for downstream application configuration

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_aadb2c_directory.this` is a managed identity platform service — no infrastructure sizing required
- `PerGB2018` Log Analytics scales with audit log ingestion volume

### ❌ Gaps
- No guidance on B2C user flow vs custom policy selection (user flows are simpler but less performant for complex scenarios)
- No token lifetime configuration — default token lifetimes may not meet application performance or security requirements

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken `.main` vs `.this` references | Align all resource names — rename `.main` resources to `.this` or migrate `.this` references to `.main` | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No Key Vault | Add `azurerm_key_vault` for B2C application secrets and token signing keys | [ ] |
| Medium | No outputs | Export `b2c_tenant_id`, `b2c_domain_name`, and `log_analytics_workspace_id` | [ ] |
| Medium | Log retention too low | Increase Log Analytics retention to ≥90 days for identity audit compliance | [ ] |
| Low | No custom domain | Document process for adding a custom domain to the B2C tenant post-deploy | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- `azurerm_aadb2c_directory` provisions the B2C tenant resource in Azure, but actual B2C configuration (user flows, identity providers, custom policies) requires the `azuread` provider pointed at the B2C tenant — this pattern only handles the infrastructure shell.
- The B2C tenant `location = "global"` variable default is misleading; the resource group location is hard-coded to `"eastus"` on line 72; this inconsistency should be resolved.
- B2C directory creation can take several minutes and is not immediately queryable; downstream resources that depend on the B2C tenant should use `depends_on` with the directory resource.
