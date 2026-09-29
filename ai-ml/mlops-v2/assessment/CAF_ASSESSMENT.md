# CAF Assessment — MLOps v2 on Azure

**Last assessed:** 2026-09-29
**Pattern:** `ai-ml/mlops-v2/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/machine-learning-operations-v2
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/8 |
| Security | ✅ Compliant | 7/8 |
| Cost Optimization | ⚠️ Partial | 4/7 |
| Operational Excellence | ✅ Compliant | 7/7 |
| Performance Efficiency | ⚠️ Partial | 3/6 |

**Overall:** ⚠️ Partial — 25/36 checks passed (~69%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on AML workspace and compute
- RBAC role assignments configured
- Diagnostic settings present
- Key Vault for credential management

### ❌ Gaps
- No availability zones on compute clusters
- No geo-redundant storage for AML artifacts
- No backup policy for AML workspace datasets
- Single-region deployment — no failover for training pipelines

---

## Security

### ✅ Compliant
- System-assigned managed identity
- RBAC role assignments (AML Data Scientist, Contributor scoped)
- Key Vault integration
- Diagnostic settings on AML workspace, Storage, Key Vault, ACR
- All 6 mandatory CAF tags with defaults including `DataClassification`
- Container Registry for custom environments

### ❌ Gaps
- No private endpoints on AML workspace (public network access enabled by default)

---

## Cost Optimization

### ✅ Compliant
- Compute cluster min_node_count = 0 (scales to zero when idle)
- VM sizes variable-driven
- Log Analytics retention configurable
- Storage SKU configurable

### ❌ Gaps
- No budget alert
- No compute quota monitoring
- Low-priority VM option not documented for training clusters

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostic settings
- Log Analytics workspace
- Application Insights connected to AML workspace
- All 6 CAF tags present
- Pipeline versioning via AML pipelines
- README and ARCHITECTURE.md present

---

## Performance Efficiency

### ✅ Compliant
- Compute cluster autoscales (min=0, max via variable)
- GPU VM sizes supported via variable

### ❌ Gaps
- No spot/low-priority compute guidance for training cost reduction
- No distributed training configuration documented
- No inference endpoint autoscale configured

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No private endpoints | Add `public_network_access_enabled = false` + private endpoint for AML |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — ML compute costs can spike |
| Medium | No spot compute docs | Add low-priority compute cluster example in README |
| Medium | No geo-redundant storage | Add `account_replication_type = "GRS"` option for artifact storage |
| Low | No inference autoscale | Document AML online endpoint autoscale configuration |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~69% | Initial assessment. No IaC changes — gaps documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
