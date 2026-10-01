# CAF Assessment — database/sql-hyperscale

**Date:** 2026-10-02
**Source:** https://learn.microsoft.com/en-us/azure/azure-sql/database/service-tier-hyperscale

---

## Overall Compliance

| Dimension | Status | Score |
|---|---|---|
| Security | ❌ Fail | Hardcoded admin password; no private endpoint; no AAD administrator |
| Reliability | ⚠️ Partial | SystemAssigned MI; Hyperscale SKU; no firewall restriction |
| Operational Excellence | ✅ Pass | Diagnostic settings allLogs + AllMetrics |
| Performance Efficiency | ✅ Pass | Hyperscale SKU with LicenseIncluded; unlimited scale-out capability |
| Cost Optimization | ❌ Fail | No budget alert — Hyperscale is expensive |
| **Overall** | **⚠️ Partial** | **~48%** |

---

## Pillar Assessment

### 1. Security

#### ✅ Passing
- SystemAssigned Managed Identity provisioned
- Diagnostic settings allLogs + AllMetrics configured
- Hyperscale SKU with LicenseIncluded reduces licensing complexity

#### ❌ Gaps
- Hardcoded admin password — plaintext credential in source control
- No private endpoint configured — server accessible over public network
- No firewall restriction — `0.0.0.0 / 0.0.0.0` or unrestricted access not confirmed restricted
- No AAD (Entra ID) administrator configured
- No Key Vault reference for admin credential management

---

### 2. Reliability

#### ✅ Passing
- Hyperscale tier provides built-in high availability via distributed page server architecture
- SystemAssigned MI reduces credential-related connectivity risks
- Diagnostic settings enable post-incident analysis

#### ❌ Gaps
- No private endpoint — public exposure creates availability risk from DDoS or brute-force
- No geo-replica (named replica) configured for cross-region DR
- No auto-failover group for automated regional failover
- Public access not disabled

---

### 3. Operational Excellence

#### ✅ Passing
- Diagnostic settings configured with allLogs + AllMetrics — comprehensive observability
- Standard CAF naming and tagging applied

#### ❌ Gaps
- No metric alerts for DTU/vCore utilization, storage, or connection failures
- No AAD administrator — access management relies solely on SQL authentication
- No runbook for scale-out or replica promotion procedures
- Hyperscale cost patterns differ significantly from standard tiers — operational awareness required

---

### 4. Performance Efficiency

#### ✅ Passing
- Hyperscale SKU provides near-instant database scale-up without downtime
- Distributed page server architecture separates compute and storage scaling
- `LicenseIncluded` simplifies licensing for new workloads

#### ❌ Gaps
- No named replica configured for read offloading (Hyperscale supports up to 30 named replicas)
- vCore count and hardware generation not verified as parameterized for environment sizing

---

### 5. Cost Optimization

#### ✅ Passing
- `LicenseIncluded` avoids separate SQL Server licensing cost
- Hyperscale storage cost model (pay per TB) may be efficient for large databases

#### ❌ Gaps
- No Azure Budget alert or cost threshold configured
- **Hyperscale is significantly more expensive than standard tiers** — budget guardrails are critical
- No reserved capacity or Azure Hybrid Benefit evaluation documented
- Auto-pause is not available for Hyperscale — compute costs are always-on

---

## Remediation Plan

| Priority | Action | Owner | Target Date |
|---|---|---|---|
| 🔴 Critical | Replace hardcoded `admin_password` with `random_password` resource + Key Vault secret | Platform Team | 2026-10-16 |
| 🟠 High | Add AAD administrator (`azurerm_mssql_server_microsoft_support_auditing_policy` + AAD admin block) | Identity Team | 2026-10-30 |
| 🟠 High | Add `azurerm_consumption_budget_resource_group` budget alert (Hyperscale costs are significant) | FinOps Team | 2026-10-30 |
| 🟡 Medium | Add `azurerm_private_endpoint` and disable public network access | Networking Team | 2026-11-13 |

---

## Revision History

| Version | Date | Author | Notes |
|---|---|---|---|
| 1.0 | 2026-10-02 | CAF Assessment Bot | Initial assessment — Hyperscale cost risk flagged as High priority |
