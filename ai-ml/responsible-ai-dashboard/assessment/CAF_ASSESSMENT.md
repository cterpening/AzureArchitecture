# CAF Assessment — Responsible AI Dashboard

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/responsible-ai-dashboard/`
**Source:** https://learn.microsoft.com/en-us/azure/machine-learning/concept-responsible-ai-dashboard
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 18/30 checks passed (~60%)

---

## Reliability

### ✅ Compliant
- Full AML stack (Key Vault, Storage, ACR, Application Insights, Log Analytics)
- System-assigned managed identity with explicit RBAC assignments
- Key Vault with purge protection and RBAC authorization

### ❌ Gaps
- No VNet or private endpoints for workspace, Storage, ACR, or Key Vault
- No compute cluster or compute instance deployed — RAI insights cannot run
- No availability zone configuration

---

## Security

### ✅ Compliant
- System-assigned managed identity with precise RBAC (Storage Contributor, Key Vault Secrets Officer, AcrPull)
- Key Vault with RBAC authorization and purge protection
- ACR with admin user disabled
- Diagnostic settings on AML workspace to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoints — all resources publicly accessible
- Diagnostic settings missing on Storage blob service, ACR, and Key Vault
- No network ACL deny on Storage account

---

## Cost Optimization

### ✅ Compliant
- Standard LRS storage and Standard ACR (cost-appropriate)
- Log Analytics on PerGB2018
- No over-provisioned tiers

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No compute cluster with scale-to-zero — RAI compute costs uncontrolled

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on AML workspace to Log Analytics
- Application Insights wired to workspace for experiment telemetry
- All 6 CAF tags present and consistently applied
- RBAC role assignments explicitly defined in code

### ❌ Gaps
- Diagnostic coverage partial — Storage, ACR, and Key Vault not covered

---

## Performance Efficiency

### ✅ Compliant
- AML workspace with Application Insights for model performance monitoring
- ACR for managed container environments (custom RAI component images)
- RBAC avoids overhead of SAS token or key management for data access

### ❌ Gaps
- No compute cluster defined — RAI calculations cannot run
- No autoscale on compute cluster
- No scale-to-zero configuration

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No compute cluster | Add `azurerm_machine_learning_compute_cluster` with scale-to-zero (`min_node_count = 0`) for RAI insights computation |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network isolation | Add VNet, subnets, private endpoints for workspace, Storage, Key Vault, and ACR |
| Medium | Missing diagnostics | Add `azurerm_monitor_diagnostic_setting` for Storage blob, ACR, and Key Vault |
| Low | No network ACL on Storage | Add `network_rules { default_action = "Deny" }` with AzureServices bypass |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% | Initial assessment. Strong RBAC posture; compute cluster and network isolation are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Like `ai-ml/aml-batch-inference`, this pattern is missing a compute cluster — the AML workspace is correctly assembled but cannot execute RAI insights without compute.
- The RBAC structure (Storage Contributor, Key Vault Secrets Officer, AcrPull) is one of the most complete in the repo.
- Scale-to-zero on the compute cluster is essential for cost control in a dashboard/batch-compute pattern.
