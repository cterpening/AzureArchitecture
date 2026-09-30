# CAF Assessment — SQL Database Security Module

**Last assessed:** 2026-09-30
**Pattern:** `database/sql-database-security-module/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-sql/database/security-overview

> **Assessment note:** This pattern is Bicep-only — no Terraform implementation exists. Assessment covers the Bicep in `bicep/main.bicep`.

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/6 | ✅ 5/6 |
| Security | ⚠️ Partial 5/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 4/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~71% — reasonable baseline with known hardening gaps
**Production score (hardening applied):** ~87% — acceptable after fixes below

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| Parameters in Bicep | Various | TLS version, firewall rules, admin credentials | Environment-specific |

---

## Reliability

### ✅ Compliant
- Azure SQL Database (PaaS) — built-in HA with 99.99% SLA
- TLS 1.2 enforced (`minimalTlsVersion: '1.2'`)
- Azure AD authentication support (`administrators` block)
- Firewall rules parametrised — can scope to known IP ranges

### ❌ Gaps
- No geo-replication or failover group configured. **Add `Microsoft.Sql/servers/failoverGroups` resource for DR.**
- No long-term backup retention configured (defaults to 7-day PITR). **Set `backupShortTermRetentionPolicies` to 35 days and add `longTermRetentionPolicies` for monthly backups.**
- No zone-redundancy setting on the database. **Set `zoneRedundant: true` on the database resource.**

---

## Security

### ✅ Compliant
- TLS 1.2 minimum enforced
- Firewall rules parameterised
- Azure AD admin authentication supported
- All 6 CAF tags present in Bicep parameters (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`)
- `public_network_access_enabled` can be disabled via parameter

### ❌ Gaps
- No managed identity on the SQL Server. **Add `identity: { type: 'SystemAssigned' }` to the server resource.**
- No auditing policy (`Microsoft.Sql/servers/auditingSettings`) — no record of data-plane access. **Enable auditing to Log Analytics or Storage Account.**
- No Advanced Threat Protection (`Microsoft.Sql/servers/securityAlertPolicies`). **Enable ATP with email notifications.**
- No Transparent Data Encryption key management — defaults to service-managed. Low risk but worth noting for regulated workloads.

---

## Cost Optimization

### ✅ Compliant
- General Purpose tier is appropriate for most workloads
- DTU/vCore model parametrised — caller can right-size
- No unnecessary companion resources deployed by default

### ❌ Gaps
- No budget alert. **Add `Microsoft.Consumption/budgets` resource scoped to the resource group.**
- No elastic pool option — individual databases are more expensive at scale. **Consider adding elastic pool for multi-tenant workloads.**

---

## Operational Excellence

### ✅ Compliant
- Bicep IaC — single `az deployment group create` command
- Parameter file (`parameters.example.json`) provided
- CAF naming convention followed
- All 6 tags applied to server and database

### ❌ Gaps
- No diagnostic settings resource in Bicep. **Add `Microsoft.Insights/diagnosticSettings` routing `SQLInsights`, `AutomaticTuning`, `QueryStoreRuntimeStatistics` to Log Analytics.**

---

## Performance Efficiency

### ✅ Compliant
- `ReadScale` available on Business Critical tier (parametrised)
- Auto-tuning available by default on Azure SQL
- Connection policy parametrised
- Index recommendations available via Azure Advisor

### ❌ Gaps
- No Query Performance Insight / Query Store configuration in IaC. **Enable Query Store via `Microsoft.Sql/servers/databases/advisors`.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No auditing policy | Add `Microsoft.Sql/servers/auditingSettings` in Bicep | [ ] |
| High | No managed identity | Add `identity: { type: 'SystemAssigned' }` to SQL server | [ ] |
| High | No diagnostic settings | Add `Microsoft.Insights/diagnosticSettings` routing to Log Analytics | [ ] |
| Medium | No geo-replication / failover group | Add `Microsoft.Sql/servers/failoverGroups` | [ ] |
| Medium | No budget alert | Add `Microsoft.Consumption/budgets` | [ ] |
| Medium | Advanced Threat Protection | Add `Microsoft.Sql/servers/securityAlertPolicies` | [ ] |
| Low | Zone redundancy | Set `zoneRedundant: true` on database | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~65% / — | Migrated from CAF_ASSESSMENTS/SQL_DATABASE_ASSESSMENT. Original Phase 5 audit. |
| B | 2026-09-30 | IBM Bob | ~71% / ~87% | Full 5-pillar refresh against actual Bicep. Identified auditing, identity, and diagnostic gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- No Terraform implementation exists for this pattern — Bicep only. If Terraform is added in future, a full Terraform-grounded assessment pass will be needed.
- The pattern is named "security-module" but functions as a general SQL Database baseline. The name is a legacy artefact from Phase 5.
