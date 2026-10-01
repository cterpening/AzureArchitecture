# CAF Assessment — database/sql-elastic-pools

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/azure-sql/database/elastic-pool-overview

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ❌ Fail | Hardcoded admin password; firewall 0.0.0.0→0.0.0.0; no private endpoint |
| Reliability | ⚠️ Partial | SystemAssigned MI; per-tenant database tagging; no private endpoint |
| Operational Excellence | ✅ Pass | AAD administrator; diagnostic setting on master DB; CAF tags |
| Performance Efficiency | ✅ Pass | Shared elastic pool with per-tenant databases; TLS1.2 |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **⚠️ Partial** | **~55%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- AAD administrator configured for the SQL server
- SystemAssigned Managed Identity provisioned
- TLS 1.2 minimum version enforced
- Diagnostic setting on master database for server-level audit events

#### ❌ Gaps
- Hardcoded admin password in variable — plaintext credential in source control
- Firewall rule `0.0.0.0 → 0.0.0.0` allows all Azure-originating services — overly permissive
- No private endpoint configured — server accessible over public network
- No Key Vault reference for admin credential management
- No Transparent Data Encryption (TDE) with Customer-Managed Key (CMK) configured

---

### 2. Reliability

#### ✅ Passing
- SystemAssigned MI reduces credential-based connectivity failures
- Per-tenant tagged databases allow granular backup and restore operations
- AAD administrator reduces risk of password-related lockout

#### ❌ Gaps
- No private endpoint — public exposure increases attack surface and potential availability disruption
- No geo-replication or failover group configured for cross-region resilience
- Pool DTU/vCore limits not verified as parameterized for environment sizing

---

### 3. Operational Excellence

#### ✅ Passing
- AAD administrator configured — enables Azure AD-based access management
- Diagnostic setting on master database captures server-level events
- Per-tenant database tagging supports chargeback and resource governance
- Standard CAF naming conventions applied

#### ❌ Gaps
- No per-database diagnostic settings — only master DB is monitored
- No metric alerts for pool DTU consumption, connection failures, or storage usage
- No runbook for tenant database provisioning or deprovisioning

---

### 4. Performance Efficiency

#### ✅ Passing
- Elastic pool architecture enables efficient compute sharing across per-tenant databases
- TLS 1.2 provides security without significant performance overhead
- SystemAssigned MI supports connection pooling via Managed Identity auth

#### ❌ Gaps
- Pool capacity (DTU/vCore min/max) not verified as parameterized for environment tiering
- No read scale-out or geo-secondary for read offloading

---

### 5. Cost Optimization

#### ✅ Passing
- Elastic pool model provides cost efficiency for multi-tenant workloads vs. individual databases
- Per-tenant tagging enables cost allocation and chargeback

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- Pool capacity may be over-provisioned without monitoring — budget alerts are critical

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🔴 Critical | Replace hardcoded `admin_password` with `random_password` resource + Key Vault secret | Platform Team | 2026-10-16 |
| 🟠 High | Remove `0.0.0.0 → 0.0.0.0` firewall rule; add `azurerm_private_endpoint` or VNet rule | Networking Team | 2026-10-30 |
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |
| 🟡 Medium | Add TDE with Customer-Managed Key (`azurerm_mssql_server_transparent_data_encryption`) | Security Team | 2026-11-13 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment |
