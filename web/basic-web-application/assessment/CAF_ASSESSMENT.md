# CAF Assessment — Basic Web Application

**Last assessed:** 2026-09-30
**Pattern:** `web/basic-web-application/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/basic-web-app

> **Assessment refresh note:** The previous assessment (Rev A, 2026-05-08) was written against an older Bicep-focused evaluation and lacked a sandbox/production split. This revision is grounded in the actual Terraform IaC.

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ✅ 6/7 | ✅ 7/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 4/5 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~72% — good baseline, SKU and staging slot gaps
**Production score (hardening applied):** ~88% — near-full compliance

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `app_service_sku` | `"B1"` | App Service Plan SKU — `S1`+ for SLA, autoscale | Cost — B1 is cheapest non-free SKU |
| `app_service_always_on` | `false` | Prevents cold starts | Not supported on Free/Shared tiers; B1 supports it but costs extra |
| `enable_staging_slot` | `false` | Blue/green staging deployment slot | B1 tier doesn't support slots — requires Standard+ |
| `database_zone_redundant` | `false` | Zone-redundant SQL Database | Requires Premium/Business Critical SKU |

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on App Service
- `https_only = true` enforced
- Health check path configurable (`var.health_check_path`, default `/health`)
- Application Insights always deployed — linked to Log Analytics workspace
- Diagnostic settings on App Service (HTTP logs, console logs, app logs, audit logs) and SQL Database (SQL Insights, auto-tuning, query store, errors) — **unconditional**

### ❌ Gaps
- `app_service_sku = "B1"` default — Basic tier has no SLA (0% uptime guarantee). **Change default to `"S1"` for any non-dev deployment.**
- `app_service_always_on = false` default — cold starts on B1. **Set `always_on = true` when using Standard+ tier.**
- No autoscale rule deployed. **Add `azurerm_monitor_autoscale_setting` for production App Service Plans.**

---

## Security

### ✅ Compliant
- System-assigned managed identity on App Service
- `https_only = true`
- `min_tls_version` on SQL and App Service (via site config)
- Key Vault deployed for secret storage
- SQL Server with Azure AD admin (`sql_aad_admin_login` + `sql_aad_admin_object_id` required inputs)
- All 6 CAF tags in `variables.tf` default (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification = "Internal"`)
- Application Insights instrumentation key injected via app settings — not hardcoded

### ❌ Gaps
- No `shared_access_key_enabled = false` on SQL Server — SQL auth still enabled alongside AAD. **Consider enforcing AAD-only with `azuread_authentication_only = true`.**

---

## Cost Optimization

### ✅ Compliant
- `B1` default keeps sandbox costs low (~$13/month)
- Log Analytics on `PerGB2018` — pay-per-use
- SQL Database SKU parameterised (`S0` default — ~$15/month)
- Optional staging slot — off by default

### ❌ Gaps
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**
- Production SKU guidance missing — no README callout that B1 is dev-only and Standard+ is needed for SLA. **Document in README.**

---

## Operational Excellence

### ✅ Compliant
- Separate `.tf` files: app-service, key-vault, monitoring, sql-database, resource-group, locals, variables, outputs
- Diagnostic settings on both App Service and SQL Database — **unconditional** (not gated behind a flag)
- Application Insights always deployed and wired to App Service via `app_settings`
- `random_string` suffix on resource names
- `subscription_id` required — no accidental cross-subscription deploys
- `health_check_path` configurable via variable

### ❌ Gaps
- `app_service_always_on` defaults to `false` — documented gap in performance (not just a flag; it's an operational concern). **Document B1 limitations in README.**

---

## Performance Efficiency

### ✅ Compliant
- Application Insights + Log Analytics — end-to-end request tracing
- Health check path on App Service — unhealthy instances removed from load balancer
- `dotnet_version` parameterised — can target current LTS
- SQL Query Store + auto-tuning diagnostics deployed unconditionally

### ❌ Gaps
- No autoscale on App Service Plan. **Add `azurerm_monitor_autoscale_setting` for Standard+ tier with CPU-based scale-out.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | `app_service_sku = "B1"` default | Change default to `"S1"` in `variables.tf` and document B1 as dev-only | [ ] |
| High | No autoscale | Add `azurerm_monitor_autoscale_setting` for Standard+ plans | [ ] |
| Medium | `always_on = false` default | Change default to `true`; add validation that B1 supports it | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Low | SQL auth alongside AAD | Add `azuread_authentication_only = true` to `azurerm_mssql_server` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~59% / — | Migrated from CAF_ASSESSMENTS/BASIC_WEB_APPLICATION_ASSESSMENT. Original Phase 5 audit against Bicep. |
| B | 2026-09-30 | IBM Bob | ~72% / ~88% | Full 5-pillar refresh against actual Terraform. Significant improvements since Phase 5 — diagnostic settings, health check, managed identity all present. Primary gaps now are B1 SKU default and missing autoscale. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern has improved significantly since the Phase 5 audit. The current Terraform has unconditional diagnostic settings on both App Service and SQL, Application Insights always deployed, and all 6 CAF tags — all of which were flagged as gaps in Rev A.
- The B1 SKU default is the most important remaining gap: it has no SLA and no support for staging slots or VNet integration. The README should make this explicit.
