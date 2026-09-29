# CAF Assessment — Azure Cosmos DB Multi-Region Write

**Last assessed:** 2026-09-29
**Pattern:** `database/azure-cosmosdb-multi-region/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/globally-distributed-mission-critical-applications-using-cosmos-db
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

> **Note:** This pattern scored significantly lower than others. The IaC lacks managed identity, diagnostic settings, Key Vault, and mandatory tag defaults — it was likely an early or minimal implementation. The remediation plan below brings it to production standard.

---

## Reliability

### ✅ Compliant
- Cosmos DB multi-region write (the core pattern)
- Automatic failover enabled
- Consistency level configurable

### ❌ Gaps
- No availability zone support on Cosmos DB regions
- No backup policy defined (periodic vs continuous backup)
- No alert on replication lag
- No circuit breaker / retry policy documented

---

## Security

### ✅ Compliant
- Cosmos DB resource deployed

### ❌ Gaps
- No managed identity on any resource
- No RBAC role assignments (using primary keys instead)
- No Key Vault for connection string storage
- No private endpoints
- No network ACLs / IP firewall on Cosmos DB
- Missing all 6 mandatory CAF tags (empty defaults)
- No diagnostic settings

---

## Cost Optimization

### ✅ Compliant
- Serverless or provisioned throughput configurable

### ❌ Gaps
- No budget alert
- No autoscale RU configuration documented
- No cost comparison between multi-region writes vs single-write multi-read

---

## Operational Excellence

### ✅ Compliant
- README and ARCHITECTURE.md present

### ❌ Gaps
- No diagnostic settings (no visibility into operations)
- No Log Analytics workspace
- No alert rules
- Missing all 6 CAF tags — no operational metadata

---

## Performance Efficiency

### ✅ Compliant
- Multi-region write enables low-latency writes globally
- Consistency level tunable (Strong → Eventual)
- Partition key strategy documented

### ❌ Gaps
- No indexing policy customization
- No RU autoscale configuration
- No throughput alert

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| **Critical** | No managed identity | Add system-assigned identity; replace primary key auth with `azurerm_role_assignment` (Cosmos DB Built-in Data Contributor) |
| **Critical** | Missing all 6 tags | Add mandatory tag defaults to `variables.tf` |
| **Critical** | No diagnostics | Add `azurerm_monitor_diagnostic_setting` for Cosmos DB account |
| High | No Key Vault | Add `azurerm_key_vault` and store connection string as secret |
| High | No private endpoint | Add `azurerm_private_endpoint` for Cosmos DB |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No backup policy | Add `backup` block with `type = "Continuous"` |
| Medium | No network ACLs | Add `ip_range_filter` and `virtual_network_rule` blocks |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~36% (stub — real IaC not at this path) | Assessment written against wrong path (empty stub). See data/cosmos-db-multi-region/ for the corrected assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
