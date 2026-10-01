# CAF Assessment — database/sql-ledger

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/azure-sql/database/ledger-overview

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ❌ Fail | main.tf is a stub — no mssql_server or mssql_database declared |
| Reliability | ❌ Fail | No server resource; no private endpoint; no managed identity |
| Operational Excellence | ⚠️ Partial | Diagnostic settings present; required_version >= 1.3.0 |
| Performance Efficiency | ❌ Fail | No server resource to assess |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **❌ Fail** | **~30%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- Diagnostic settings allLogs + AllMetrics present at module level
- `required_version >= 1.3.0` enforces modern Terraform provider with ledger support

#### ❌ Gaps
- `main.tf` is a stub — `azurerm_mssql_server` and `azurerm_mssql_database` are not declared
- No managed identity configured
- No admin credentials management — no Key Vault reference
- No private endpoint or firewall configuration
- No AAD administrator block
- TLS 1.2 enforcement not configured
- `ledger_enabled = true` cannot be verified on a database that does not exist

---

### 2. Reliability

#### ✅ Passing
- Module versioning (`required_version >= 1.3.0`) ensures compatibility with current provider features

#### ❌ Gaps
- No `azurerm_mssql_server` or `azurerm_mssql_database` resource declared
- No geo-replication, failover group, or backup policy configurable without a server
- Diagnostic settings are orphaned — no resource to emit diagnostics
- No private endpoint to protect against network-level disruption

---

### 3. Operational Excellence

#### ✅ Passing
- Diagnostic settings (allLogs + AllMetrics) configured at the module level
- `required_version >= 1.3.0` ensures provider compatibility for ledger features
- Standard module file structure present

#### ❌ Gaps
- Diagnostic settings are orphaned — no server or database resource to attach them to
- No metric alerts configured
- No outputs defined for downstream resource consumption
- No variables defined for server/database parameters

---

### 4. Performance Efficiency

#### ✅ Passing
- Module structure allows parameterized SKU selection once the server resource is added

#### ❌ Gaps
- No server or database resource to configure or assess
- Ledger overhead characteristics not documented or considered in SKU selection
- No connection pooling or read-scale configuration

---

### 5. Cost Optimization

#### ✅ Passing
- Module variables framework supports environment-specific SKU parameterization

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- No server resource to associate costs with
- Ledger databases require verified storage (Azure Confidential Ledger) — additional cost not documented

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🔴 Critical | Add `azurerm_mssql_server` with SystemAssigned MI, TLS 1.2, and AAD administrator; add `azurerm_mssql_database` with `ledger_enabled = true` | Platform Team | 2026-10-16 |
| 🟠 High | Add `random_password` resource + Key Vault secret for server admin credentials | Platform Team | 2026-10-30 |
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment — stub pattern, core resources absent |
