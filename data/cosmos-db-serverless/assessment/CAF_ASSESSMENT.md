# CAF Assessment — Cosmos DB Serverless

**Last assessed:** 2026-10-02
**Pattern:** `data/cosmos-db-serverless/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/4 |
| Security | ⚠️ Partial | 2/5 |
| Cost Optimization | ❌ Gaps | 1/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 2/4 |

**Overall:** ⚠️ Partial — 11/21 checks passed (~52%)

---

## Reliability

### ✅ Compliant
- Serverless capability enabled — no capacity pre-provisioning risk
- System-assigned managed identity provisioned

### ❌ Gaps
- No explicit backup policy block — relying on Cosmos DB defaults only
- No private endpoint — public access exposes account to availability incidents

---

## Security

### ✅ Compliant
- System-assigned managed identity for service authentication
- The Terraform monitoring option forwards the Cosmos `allLogs` category group to Log Analytics.

### ❌ Gaps
- No `azurerm_private_endpoint` for Cosmos DB account
- Public access not disabled — no `ip_range_filter` or `virtual_network_rule`
- No customer-managed key configured

---

## Cost Optimization

### ✅ Compliant
- Serverless tier eliminates idle provisioned throughput cost

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No cost alert on RU consumption spikes — serverless can generate unexpected spend

---

## Operational Excellence

### ✅ Compliant
- The Terraform monitoring option exports the Cosmos `allLogs` category group.
- System-assigned managed identity reduces credential surface
- CAF-consistent tags applied
- Serverless mode simplifies capacity management

### ❌ Gaps
- No alert rule for throttled requests (429) or high RU consumption

---

## Performance Efficiency

### ✅ Compliant
- Serverless auto-scales RU/s per request with no pre-provisioning
- Diagnostic telemetry supports query performance analysis

### ❌ Gaps
- No partition key strategy guidance — hot partitions degrade serverless performance
- No indexing policy customization for query optimization

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No private endpoint | Add `azurerm_private_endpoint` + `azurerm_private_dns_zone` for `Microsoft.AzureCosmosDB` |
| High | Public access not restricted | Add `ip_range_filter` or `virtual_network_rule` block to Cosmos DB account |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No explicit backup policy | Add `backup` block with `type = "Periodic"` and retention settings |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. |
