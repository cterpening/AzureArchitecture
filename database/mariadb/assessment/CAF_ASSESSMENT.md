# CAF Assessment — database/mariadb

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/mariadb/overview

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ❌ Fail | main.tf is a stub — no server resource declared |
| Reliability | ❌ Fail | No server resource; no private endpoint; hardcoded 30-day retention |
| Operational Excellence | ⚠️ Partial | Diagnostic settings + CAF tags present but no actual server |
| Performance Efficiency | ❌ Fail | No server resource to assess |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **❌ Fail** | **~36%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- UAI (User-Assigned Identity) provisioned
- Diagnostic settings allLogs + AllMetrics configured at the module level
- CAF tags applied

#### ❌ Gaps
- `main.tf` is a stub — `azurerm_mariadb_server` resource is not declared
- No TLS enforcement (min_tls_version) configured
- No admin credentials management — no Key Vault reference
- No private endpoint or VNet rule for network isolation
- **Note:** Azure Database for MariaDB is deprecated — migration to MySQL Flexible Server is recommended

---

### 2. Reliability

#### ✅ Passing
- UAI provisioned for identity-based access patterns

#### ❌ Gaps
- No `azurerm_mariadb_server` declared — the core resource is absent
- No geo-redundant backup configuration
- `backup_retention_days` hardcoded to 30 — should be a variable
- No replica server or high-availability configuration
- **Deprecation Risk:** MariaDB service retirement means no new HA features will be added

---

### 3. Operational Excellence

#### ✅ Passing
- Diagnostic settings (allLogs + AllMetrics) configured
- CAF tag set applied across resources

#### ❌ Gaps
- No server resource to emit diagnostics — diagnostic settings are orphaned
- No alerting rules for server health, storage, or connection metrics
- No migration plan to MySQL Flexible Server documented

---

### 4. Performance Efficiency

#### ✅ Passing
- Module structure supports parameterized SKU selection

#### ❌ Gaps
- No actual server resource to configure or tune
- MariaDB is deprecated — performance investment should redirect to MySQL Flexible Server

---

### 5. Cost Optimization

#### ✅ Passing
- Module variables allow SKU parameterization when server is added

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- Continued investment in deprecated MariaDB service is a cost risk

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🔴 Critical | Add `azurerm_mariadb_server` with `ssl_enforcement_enabled=true`, `min_tls_version=TLS1_2`, `geo_redundant_backup_enabled=true`, and admin credentials from Key Vault | Platform Team | 2026-10-16 |
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |
| 🟡 Medium | Add private endpoint + VNet rule for network isolation | Networking Team | 2026-11-13 |
| 🟡 Medium | Evaluate and plan migration from deprecated MariaDB to Azure Database for MySQL Flexible Server | Architecture Team | 2026-11-13 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment — MariaDB is deprecated; migration recommended |
