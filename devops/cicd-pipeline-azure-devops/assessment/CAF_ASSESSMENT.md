# CAF Assessment — CI/CD Pipeline with Azure DevOps

**Last assessed:** 2026-09-29
**Pattern:** `devops/cicd-pipeline-azure-devops/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/devops-dotnet-baseline
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardened) |
|---|---|---|
| Reliability | ⚠️ Partial 5/8 | ✅ 7/8 |
| Security | ✅ 7/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 7/7 | ✅ 7/7 |
| Performance Efficiency | ⚠️ Partial 4/6 | ✅ 5/6 |

**Sandbox score:** ~75%
**Production score:** ~90%

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on all compute resources
- RBAC role assignments configured
- Diagnostic settings across storage, SQL, Key Vault
- Log Analytics workspace
- App Service Plan with autoscale (`min_count`/`max_count`)
- Key Vault for pipeline secrets

### ❌ Gaps
- No availability zone on App Service Plan or SQL Database
- No geo-redundant SQL Database (single region)
- No App Service deployment slot for zero-downtime deploys

---

## Security

### ✅ Compliant
- System-assigned managed identity
- RBAC role assignments (SQL, Storage, Key Vault)
- Key Vault with RBAC, soft delete, purge protection
- All 6 mandatory CAF tags with defaults
- Diagnostic settings comprehensive (storage, SQL, Key Vault, App Service)
- Container Registry with admin account disabled

### ❌ Gaps
- No private endpoints on any resources (pipeline agents connect publicly)

---

## Cost Optimization

### ✅ Compliant
- App Service Plan SKU variable-driven
- SQL Database SKU configurable
- Log Analytics retention configurable
- Container Registry SKU configurable

### ❌ Gaps
- No budget alert (CI/CD pipelines with parallel jobs can generate unexpected compute costs)
- No Azure DevOps parallel job quota guidance
- No scale-down policy for non-business hours

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostic settings (storage.tf, sql-database.tf, key-vault.tf)
- Application Insights on App Service
- All 6 CAF tags present
- RBAC separating pipeline identity from developer access
- README and ARCHITECTURE.md present

---

## Performance Efficiency

### ✅ Compliant
- App Service autoscale configured
- Container Registry for fast image pulls
- SQL Database SKU configurable for workload

### ❌ Gaps
- No self-hosted agent pool sizing guidance
- No pipeline caching strategy documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No private endpoints | Add private endpoints for SQL, Key Vault, Container Registry |
| Medium | No AZ on SQL/App Service | Add `zone_redundant = true` on App Service Plan; `azurerm_mssql_database` zone config |
| Medium | No deployment slots | Add `azurerm_app_service_slot` for staging/swap pattern |
| Low | No geo-redundant SQL | Document active geo-replication option in README |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 75% / 90% | Initial assessment. Phase 5 partial data incorporated. No IaC changes — gaps in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
