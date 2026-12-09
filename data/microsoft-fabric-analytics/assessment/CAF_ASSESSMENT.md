# CAF Assessment — Microsoft Fabric Analytics

**Historical baseline assessed:** 2026-10-02
**Pattern:** `data/microsoft-fabric-analytics/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

The tables below retain the October baseline. On December 9, 2026, local tests verified optional Terraform capacity provisioning, the Bicep capacity name correction, and a separate product account with a workspace-specific firewall rule, container-scoped access and blob-service audit logs. The original companion account keeps its previous network policy. Production tenant access reviews, budget controls, resilience and private endpoint selection still require environment evidence. [Current behavior and test instructions](../README.md)

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/4 |
| Security | ⚠️ Partial | 2/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ❌ Gaps | 1/4 |

**Historical total:** ⚠️ Partial — 9/21 checks passed (43%).

---

## Reliability

### ✅ Compliant
- UAI with `Storage Blob Data Contributor` RBAC on ADLS Gen2
- ADLS Gen2 raw + curated filesystems defined for structured data lifecycle

### ❌ Gaps
- No Microsoft Fabric capacity resource — analytics workloads have no dedicated compute
- No private endpoint — storage access traverses public network

---

## Security

### ✅ Compliant
- User-assigned managed identity (UAI) with scoped RBAC on ADLS Gen2
- Diagnostic settings forwarded to Log Analytics Workspace

### ❌ Gaps
- No Microsoft Fabric capacity — no Fabric workspace access governance
- No `azurerm_private_endpoint` for ADLS Gen2 storage
- No network rule set restricting storage public access

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No Fabric capacity SKU guidance — F2 vs F4 vs F8 not specified
- No ADLS Gen2 lifecycle management policy for cold tier tiering

---

## Operational Excellence

### ✅ Compliant
- UAI RBAC provides declarative, auditable storage access
- ADLS Gen2 raw/curated filesystem separation enforces data lifecycle
- Diagnostic settings forwarded to Log Analytics Workspace
- CAF-consistent tags applied

### ❌ Gaps
- No alert rule for storage access failures or RBAC denials

---

## Performance Efficiency

### ✅ Compliant
- ADLS Gen2 with HNS provides high-throughput Fabric-compatible storage

### ❌ Gaps
- No Fabric capacity provisioned — Fabric workloads compete for shared capacity
- No guidance on raw/curated tier partitioning strategy for query performance
- No private endpoint — storage I/O not optimized for VNet-local compute

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No Fabric capacity resource | Add `azurerm_resource_group_template_deployment` for Fabric capacity or use `azurerm_fabric_capacity` when GA |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No private endpoint for ADLS Gen2 | Add `azurerm_private_endpoint` for storage `dfs` sub-resource + private DNS zone |
| Medium | No storage network rules | Set `network_rules { default_action = "Deny" }` on storage account |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~55% | Initial assessment. |
