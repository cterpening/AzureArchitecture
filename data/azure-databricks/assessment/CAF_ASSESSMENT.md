# CAF Assessment — Azure Databricks

**Last assessed:** 2026-10-02
**Pattern:** `data/azure-databricks/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ❌ Gaps | 1/4 |
| Security | ❌ Gaps | 1/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ⚠️ Partial | 2/4 |
| Performance Efficiency | ❌ Gaps | 1/3 |

**Overall:** ⚠️ Partial — 5/19 checks passed (~48%)

---

## Reliability

### ✅ Compliant
- User-assigned managed identity (UAI) provisioned for workload authentication

### ❌ Gaps
- No VNet injection — Databricks nodes deployed in Microsoft-managed VNet with public IPs
- No ADLS Gen2 storage backing for Delta Lake; no durable storage tier
- No Unity Catalog or Delta configured for data reliability guarantees

---

## Security

### ✅ Compliant
- User-assigned managed identity provisioned

### ❌ Gaps
- No VNet injection and `no_public_ip` not set — Databricks cluster nodes are publicly reachable
- No `azurerm_private_endpoint` for Databricks workspace
- No ADLS Gen2 with RBAC — no secure data plane storage
- No Key Vault integration for secret management

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No cluster auto-termination policy defined in pattern
- No spot/preemptible instance guidance

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings forwarded to Log Analytics Workspace
- CAF-consistent tags applied to resources

### ❌ Gaps
- No RBAC role assignments linking UAI to storage or Key Vault
- No alerting on cluster failures or job errors

---

## Performance Efficiency

### ✅ Compliant
- UAI enables credential-free access to downstream services

### ❌ Gaps
- No autoscale configuration on Databricks cluster
- No Delta Lake / Unity Catalog for optimized query performance

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | No VNet injection | Add public + private subnets with `Microsoft.Databricks/workspaces` delegation; set `no_public_ip = true` |
| High | No ADLS Gen2 storage | Add `azurerm_storage_account` with HNS enabled + RBAC `Storage Blob Data Contributor` to UAI |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No private endpoint | Add `azurerm_private_endpoint` for Databricks workspace (browser auth sub-resource) |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~48% | Initial assessment. |
