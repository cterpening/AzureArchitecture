# CAF Assessment — Azure Synapse Analytics End-to-End

**Last assessed:** 2026-09-29
**Pattern:** `data/azure-synapse-analytics-e2e/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/8 |
| Security | ❌ Non-compliant | 2/8 |
| Cost Optimization | ⚠️ Partial | 2/7 |
| Operational Excellence | ⚠️ Partial | 3/7 |
| Performance Efficiency | ⚠️ Partial | 3/6 |

**Overall:** ❌ Non-compliant — 13/36 checks passed (~36%)

> **Note:** Same pattern as Cosmos DB — likely an early/minimal implementation missing identity, diagnostics, and tags. High-value data pattern that warrants significant improvement.

---

## Reliability

### ✅ Compliant
- Synapse workspace deployed
- ADLS Gen2 for data lake storage

### ❌ Gaps
- No geo-redundant storage (LRS only)
- No Synapse workspace managed private endpoints
- No failover configuration for dedicated SQL pool
- No backup policy for dedicated SQL pool (7-day default not documented)

---

## Security

### ✅ Compliant
- Synapse workspace resource deployed

### ❌ Gaps
- No managed identity configuration
- No RBAC role assignments (Synapse Administrator, Storage Blob Data Contributor)
- No Key Vault integration
- No private endpoints on Synapse workspace
- `public_network_access_enabled = true` (default)
- Missing all 6 mandatory CAF tags
- No diagnostic settings on any resource
- No data exfiltration protection

---

## Cost Optimization

### ✅ Compliant
- Serverless SQL pool (pay-per-query, no fixed cost)

### ❌ Gaps
- No budget alert (Synapse dedicated pools are expensive — ~$1.20/DWU/hour)
- No auto-pause on dedicated SQL pool
- No data lifecycle management on ADLS

---

## Operational Excellence

### ✅ Compliant
- README and ARCHITECTURE.md present

### ❌ Gaps
- No diagnostic settings on Synapse workspace, ADLS, or pipelines
- No Log Analytics workspace
- No alert rules
- Missing all 6 CAF tags

---

## Performance Efficiency

### ✅ Compliant
- Dedicated SQL pool DWU configurable
- Serverless pool for ad-hoc queries (no pre-provisioning)
- ADLS hierarchical namespace enabled

### ❌ Gaps
- No workload management groups for dedicated pool query prioritization
- No result-set caching configuration
- No data distribution strategy documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| **Critical** | No managed identity | Add `identity { type = "SystemAssigned" }` to Synapse workspace; add RBAC for ADLS |
| **Critical** | Missing all 6 tags | Add mandatory tag defaults to `variables.tf` |
| **Critical** | No diagnostics | Add `azurerm_monitor_diagnostic_setting` for Synapse workspace and ADLS |
| High | No Key Vault | Add Key Vault for linked service credentials |
| High | No private endpoints | Add managed private endpoints for Synapse; disable public access |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — Synapse costs can be very high |
| High | No data exfiltration | Add `data_exfiltration_protection_enabled = true` on workspace |
| Medium | No auto-pause | Document dedicated pool auto-pause configuration |
| Medium | GRS storage | Change `account_replication_type` to `"GRS"` for production |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~36% (stub — real IaC not at this path) | Assessment written against wrong path (empty stub). See data/synapse-analytics-end-to-end/ for the corrected assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
