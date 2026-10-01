# CAF Assessment — Azure HDInsight

**Last assessed:** 2026-10-02
**Pattern:** `data/azure-hdinsight/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ❌ Gaps | 2/5 |
| Security | ❌ Gaps | 1/6 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ⚠️ Partial | 2/4 |
| Performance Efficiency | ❌ Gaps | 1/4 |

**Overall:** ⚠️ Partial — 6/22 checks passed (~42%)

---

## Reliability

### ✅ Compliant
- ADLS Gen2 with hierarchical namespace (HNS) used as cluster storage
- TLS 1.2 enforced on cluster connections

### ❌ Gaps
- Hardcoded plaintext gateway and SSH passwords — credentials exposed in state file
- No VNet integration — cluster is publicly accessible
- No autoscale on worker nodes for elastic batch processing

---

## Security

### ✅ Compliant
- TLS 1.2 enforced

### ❌ Gaps
- Hardcoded plaintext passwords for gateway and SSH (critical credential exposure)
- Storage authenticated via storage account key instead of managed identity
- No VNet integration or subnet delegation
- No `azurerm_private_endpoint` for cluster
- No Key Vault references for secrets

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No autoscale on worker nodes — cluster over-provisioned during idle periods
- No cluster schedule-based scale-down for batch workloads

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings forwarded to Log Analytics Workspace
- ADLS Gen2 HNS provides structured storage for Hadoop-compatible jobs

### ❌ Gaps
- Storage key authentication blocks audit trail — managed identity required
- No alert rules for cluster node failures or YARN resource contention

---

## Performance Efficiency

### ✅ Compliant
- ADLS Gen2 provides high-throughput storage suitable for HDInsight workloads

### ❌ Gaps
- No autoscale on worker nodes — cannot respond to variable workload demands
- Storage key auth bypasses optimized managed identity data path
- No guidance on head node sizing for coordinator role

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Hardcoded plaintext passwords | Replace with `random_password` resources + store in Key Vault; reference via KV secret data source |
| High | Storage key auth | Change storage block to use `managed_identity` auth; assign `Storage Blob Data Contributor` to cluster MI |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No VNet integration | Add VNet + subnet; set `virtual_network_id` and `subnet_id` on HDInsight resource |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~42% | Initial assessment. |
