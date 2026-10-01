# CAF Assessment — AML Batch Inference

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/aml-batch-inference/`
**Source:** https://learn.microsoft.com/en-us/azure/machine-learning/how-to-use-batch-endpoint
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ✅ Compliant | 5/6 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 23/33 checks passed (~70%)

---

## Reliability

### ✅ Compliant
- Full AML stack (Key Vault, Storage, ACR, Application Insights, Log Analytics)
- Compute cluster scales to zero when idle (scale-to-zero configured)
- Key Vault with RBAC authorization and purge protection
- Diagnostic settings on AML cluster and job events

### ❌ Gaps
- No VNet or subnet attachment for AML compute cluster (public compute nodes)
- No private endpoints for Storage, ACR, or Key Vault
- No availability zone configuration

---

## Security

### ✅ Compliant
- System-assigned managed identity with RBAC role assignments (Storage Blob Data Contributor, AcrPull, Key Vault Secrets User)
- Key Vault with RBAC authorization and purge protection
- Storage TLS 1.2 enforced
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet or private endpoints — all resources publicly accessible
- No subnet_id on AML compute cluster (compute nodes on public network)
- Diagnostic settings missing on Storage blob service, ACR, and Key Vault
- No network ACL deny on Storage account

---

## Cost Optimization

### ✅ Compliant
- Compute cluster scales to zero nodes when idle (`scale_settings { min_node_count = 0 }`)
- Low-priority VM option available for batch inference
- Log Analytics on PerGB2018
- Standard SKU resources throughout

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on AML workspace streaming to Log Analytics
- Application Insights wired to AML workspace
- RBAC role assignments explicitly defined in code
- All 6 CAF tags present

### ❌ Gaps
- Diagnostic settings missing on Storage, ACR, and Key Vault

---

## Performance Efficiency

### ✅ Compliant
- Scale-to-zero on compute cluster avoids idle costs
- Dedicated compute cluster per batch inference workload
- ACR for container image management
- Variable-driven VM size for compute cluster

### ❌ Gaps
- No parallel node configuration documented (max_node_count tuning guidance absent)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | Compute cluster public | Add `subnet_id` reference to `azurerm_machine_learning_compute_cluster` resource block |
| Medium | No network isolation | Add VNet + subnets + private endpoints for Storage, Key Vault, and ACR |
| Medium | Missing diagnostics | Add `azurerm_monitor_diagnostic_setting` for Storage blob, ACR, and Key Vault |
| Low | No network ACL on Storage | Add `network_rules { default_action = "Deny" }` with AzureServices bypass |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~70% | Initial assessment. Strong identity and scale posture; compute network isolation and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Scale-to-zero compute is one of the strongest cost optimization practices in the repo — this is an excellent model for other batch patterns.
- Adding `subnet_id` to the compute cluster is the highest-security-impact change: it moves compute nodes off the public internet.
