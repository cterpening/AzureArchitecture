# CAF Assessment — database/sql-managed-instance

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/sql-managed-instance-paas-overview

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ⚠️ Partial | Admin password defaults to ChangeMe123!; KV network_acls=Allow |
| Reliability | ✅ Pass | Full VNet isolation; UAI attached; Key Vault with purge protection |
| Operational Excellence | ✅ Pass | Diagnostic settings; DataClassification=Confidential; 90-day KV soft-delete |
| Performance Efficiency | ✅ Pass | Delegation + NSG + route table — all SQLMI requirements met |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **⚠️ Partial** | **~65%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- Full VNet isolation: delegation, NSG, and route table all configured — SQLMI network requirements fully met
- UAI (User-Assigned Identity) attached to the instance `identity` block — actively used
- Key Vault provisioned with purge protection enabled and 90-day soft-delete retention
- Diagnostic settings configured for operational visibility
- `DataClassification = Confidential` tag applied

#### ❌ Gaps
- Admin password variable defaults to `ChangeMe123!` — predictable default credential, risk of accidental deployment with weak password
- Key Vault `network_acls.default_action = Allow` — KV accessible from all networks; should be `Deny` with explicit IP/VNet allowlisting
- No AAD (Entra ID) administrator configured — SQL-only authentication cannot be phased out
- No enforcement of AAD-only authentication mode

---

### 2. Reliability

#### ✅ Passing
- Full VNet isolation (delegation + NSG + route table) ensures stable, isolated network connectivity
- UAI actively attached — identity-based access reduces credential rotation downtime risk
- Key Vault with purge protection and 90-day soft-delete prevents accidental key/secret loss
- Diagnostic settings provide visibility for incident response

#### ❌ Gaps
- No auto-failover group configured for cross-region failover
- No secondary SQLMI instance defined for geo-redundant deployment
- Backup retention period not verified as parameterized

---

### 3. Operational Excellence

#### ✅ Passing
- Diagnostic settings configured for operational monitoring
- Key Vault 90-day soft-delete supports safe secret rotation workflows
- `DataClassification = Confidential` ensures appropriate governance controls
- UAI attached — supports automated operations via managed identity
- Standard CAF naming and tagging applied

#### ❌ Gaps
- `ChangeMe123!` default password is an operational risk — deployments without explicit override are insecure
- KV `network_acls.default_action = Allow` means KV is accessible from any network — violates least-privilege
- No AAD administrator — access management limited to SQL authentication
- No metric alerts configured for storage, connection failures, or vCore utilization

---

### 4. Performance Efficiency

#### ✅ Passing
- Delegation + NSG + route table configuration meets all SQLMI networking requirements, ensuring optimal connectivity
- UAI reduces latency from credential re-authentication
- SQLMI provides full SQL Server compatibility with PaaS management overhead removed

#### ❌ Gaps
- vCore count and hardware generation not verified as parameterized for environment tiering
- No read-scale or geo-secondary replica for read offloading

---

### 5. Cost Optimization

#### ✅ Passing
- UAI-based access reduces operational overhead that could otherwise incur manual remediation costs
- Key Vault purge protection and soft-delete prevent costly accidental secret deletion scenarios

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- SQL Managed Instance has significant baseline cost (vCore model) — budget guardrails are critical
- No reserved capacity or Azure Hybrid Benefit evaluation documented

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🔴 Critical | Replace `ChangeMe123!` default with `random_password` resource + Key Vault secret (remove variable default) | Platform Team | 2026-10-16 |
| 🟠 High | Set Key Vault `network_acls.default_action = "Deny"` with explicit subnet/IP allowlist | Security Team | 2026-10-30 |
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |
| 🟡 Medium | Add `azurerm_mssql_managed_instance_active_directory_administrator` for AAD auth | Identity Team | 2026-11-13 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment — strongest network posture in SQLMI group |
