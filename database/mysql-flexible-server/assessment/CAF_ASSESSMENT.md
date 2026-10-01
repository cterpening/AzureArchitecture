# CAF Assessment — database/mysql-flexible-server

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/mysql/flexible-server/overview

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ⚠️ Partial | No private endpoint; UAI not attached |
| Reliability | ⚠️ Partial | geo_redundant_backup hardcoded false; HA dynamic but unvalidated |
| Operational Excellence | ✅ Pass | MySqlAuditLogs + MySqlSlowLogs diagnostic categories; secure transport enforced |
| Performance Efficiency | ✅ Pass | Dynamic HA block; require_secure_transport=ON |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **⚠️ Partial** | **~55%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- `require_secure_transport = ON` enforced — all connections must use TLS
- `MySqlAuditLogs` diagnostic category captures authentication and DDL events
- Dynamic HA block structure present

#### ❌ Gaps
- No private endpoint configured — server accessible over public network
- UAI declared but not attached to the server `identity` block
- No Key Vault reference for admin credential management
- No delegated subnet or private DNS zone for VNet integration

---

### 2. Reliability

#### ✅ Passing
- Dynamic HA block allows HA mode to be toggled per environment
- `require_secure_transport` reduces risk of man-in-the-middle attacks that could cause connection loss

#### ❌ Gaps
- `geo_redundant_backup_enabled` hardcoded to `false` — cross-region backup disabled
- No parameterization of geo-redundant backup for production environments
- No read replica or cross-region secondary configured

---

### 3. Operational Excellence

#### ✅ Passing
- `MySqlAuditLogs` and `MySqlSlowLogs` diagnostic categories configured — comprehensive query and access logging
- `require_secure_transport = ON` reduces attack surface
- Standard CAF naming and tagging applied

#### ❌ Gaps
- UAI not attached — automated management operations using managed identity will fail silently
- No metric alerts configured for slow queries or replication lag
- No backup/restore runbook documented

---

### 4. Performance Efficiency

#### ✅ Passing
- Dynamic HA block supports production vs. non-production SKU differentiation
- `require_secure_transport` with TLS 1.2 has negligible latency impact on modern clients
- `MySqlSlowLogs` enables proactive slow-query identification

#### ❌ Gaps
- No read replica for offloading read-heavy analytical workloads
- Compute and storage SKUs not verified as parameterized for tiered sizing

---

### 5. Cost Optimization

#### ✅ Passing
- Dynamic HA block avoids always-on standby cost in non-production environments
- Flexible server compute/storage independent scaling supports right-sizing

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- `geo_redundant_backup_enabled = false` is a cost saving but a reliability risk in production

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |
| 🟡 Medium | Add private endpoint + delegated subnet + `azurerm_private_dns_zone` for MySQL Flexible Server | Networking Team | 2026-11-13 |
| 🟡 Medium | Change `geo_redundant_backup_enabled` from hardcoded `false` to variable with `default = true` | Platform Team | 2026-11-13 |
| 🟢 Low | Attach UAI to server `identity` block to activate managed identity | Platform Team | 2026-11-27 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment |
