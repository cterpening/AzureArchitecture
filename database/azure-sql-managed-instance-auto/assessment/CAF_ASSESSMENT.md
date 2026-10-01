# CAF Assessment — database/azure-sql-managed-instance-auto

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/sql-managed-instance-paas-overview

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ⚠️ Partial | Hardcoded admin password; no AAD administrator |
| Reliability | ❌ Fail | No auto-failover group despite pattern name |
| Operational Excellence | ✅ Pass | Diagnostic settings allLogs + metrics |
| Performance Efficiency | ✅ Pass | Dedicated subnet with full network isolation |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **⚠️ Partial** | **~60%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- Full dedicated subnet with delegation, route table, and NSG configured — SQLMI network requirements met
- SystemAssigned Managed Identity provisioned
- Diagnostic settings configured with allLogs + metrics

#### ❌ Gaps
- Hardcoded admin password in variable — plaintext credential in source control
- No Azure AD (Entra ID) administrator configured for the managed instance
- No Key Vault reference for password storage or rotation
- AAD-only authentication not enforced

---

### 2. Reliability

#### ✅ Passing
- Dedicated VNet integration provides network-level isolation
- SystemAssigned MI supports identity-based access for downstream dependencies

#### ❌ Gaps
- No `azurerm_mssql_managed_instance_failover_group` configured — contradicts the "auto" pattern name
- No secondary managed instance defined for failover target
- RTO/RPO objectives cannot be met without an active failover group
- No geo-redundant backup configuration verified

---

### 3. Operational Excellence

#### ✅ Passing
- Diagnostic settings configured with allLogs + metrics categories
- Standard CAF naming and tagging applied
- SystemAssigned MI enables secure operations without stored credentials

#### ❌ Gaps
- No alerts defined for instance health, storage usage, or connection failures
- No runbook defined for failover group promotion procedures

---

### 4. Performance Efficiency

#### ✅ Passing
- Dedicated subnet with delegation provides dedicated network resources for SQLMI
- Route table configured to meet SQLMI routing requirements

#### ❌ Gaps
- No read-scale or secondary replica for read offloading
- SKU (vCore count, hardware generation) not parameterized for environment tiering

---

### 5. Cost Optimization

#### ✅ Passing
- License type and vCore count can be sized per environment

#### ❌ Gaps
- No Azure Budget alert or spending threshold configured
- SQL Managed Instance has significant baseline cost — budget guardrails are essential

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🔴 Critical | Replace hardcoded `admin_password` with `random_password` resource + Key Vault secret | Platform Team | 2026-10-16 |
| 🟠 High | Add `azurerm_mssql_managed_instance_failover_group` with secondary instance for auto-failover | Platform Team | 2026-10-30 |
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |
| 🟡 Medium | Add `azurerm_mssql_managed_instance_active_directory_administrator` for AAD auth | Identity Team | 2026-11-13 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment |
