# CAF Assessment — database/postgresql-flexible-server

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/overview

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ✅ Pass | random_password + KV secret; AD auth; TLS1.2; private DNS zone |
| Reliability | ⚠️ Partial | geo_redundant_backup=false by default; HA disabled by default |
| Operational Excellence | ✅ Pass | log_connections + log_duration; DataClassification=Confidential |
| Performance Efficiency | ✅ Pass | Delegated subnet + private DNS zone for network isolation |
| Cost Optimization | ❌ Fail | No budget alert |
| **Overall** | **⚠️ Partial** | **~72%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- Admin password managed via `random_password` resource + Key Vault secret — no hardcoded credentials
- Azure AD (Entra ID) authentication enabled
- TLS 1.2 minimum version enforced (`ssl_minimal_tls_version_enforced`)
- `log_connections` and `log_duration` server parameters enabled for audit trails
- Delegated subnet + private DNS zone configured for full VNet integration
- `DataClassification = Confidential` tag applied

#### ❌ Gaps
- UAI declared but not attached to the server `identity` block — managed identity provisioned but inactive
- AAD-only authentication not enforced (password auth still permitted alongside AAD)

---

### 2. Reliability

#### ✅ Passing
- Delegated subnet provides stable network integration
- Private DNS zone ensures consistent DNS resolution across failover events
- AD auth reduces credential-related connectivity failures

#### ❌ Gaps
- `geo_redundant_backup_enabled = false` by default — cross-region backup disabled for all environments unless overridden
- High availability (`high_availability` block) disabled by default — no AZ-redundant standby
- No read replica configured for cross-region DR

---

### 3. Operational Excellence

#### ✅ Passing
- `log_connections` and `log_duration` server parameters provide detailed connection audit logging
- `DataClassification = Confidential` tag ensures appropriate governance classification
- Standard CAF naming, tagging, and module structure applied
- Key Vault integration provides centralized credential management

#### ❌ Gaps
- UAI not attached — automated operations using managed identity will fail
- No metric alerts configured for connection count, replication lag, or storage saturation
- No runbook for HA failover or backup restore procedures

---

### 4. Performance Efficiency

#### ✅ Passing
- Delegated subnet + private DNS zone eliminates public internet routing for database access
- Flexible server allows independent compute and storage scaling
- `log_duration` captures slow queries for proactive performance tuning

#### ❌ Gaps
- HA disabled by default — enabling it will require a compute tier that supports standby
- No read replica configured for analytical offload
- Compute SKU not verified as parameterized for environment-specific sizing

---

### 5. Cost Optimization

#### ✅ Passing
- `geo_redundant_backup_enabled` and `high_availability` mode as variables allows non-production environments to opt out of higher-cost features
- Flexible server compute/storage independent scaling supports right-sizing

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- Default-false on HA and geo-backup risks production deployments missing these settings unless explicitly overridden

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert | FinOps Team | 2026-10-30 |
| 🟡 Medium | Change `geo_redundant_backup_enabled` to variable with `default = true`; change `high_availability` mode variable to `default = "ZoneRedundant"` | Platform Team | 2026-11-13 |
| 🟢 Low | Attach UAI to server `identity` block to activate managed identity | Platform Team | 2026-11-27 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment — strongest security posture in database/ group |
