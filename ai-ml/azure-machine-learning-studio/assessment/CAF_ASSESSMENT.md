# CAF Assessment — Azure Machine Learning Studio

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/azure-machine-learning-studio/`
**Source:** https://learn.microsoft.com/en-us/azure/machine-learning/overview-what-is-azure-machine-learning
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 17/30 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- Key Vault with purge protection enabled
- System-assigned managed identity on AML workspace
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet or private endpoints for ML workspace, Storage, or Key Vault
- Hardcoded dummy tenant ID in Key Vault (`00000000-0000-0000-0000-000000000000`) — will break in production
- No compute cluster or compute instance defined — training/inference infrastructure absent

---

## Security

### ✅ Compliant
- Key Vault with purge protection and RBAC authorization mode
- System-assigned managed identity on AML workspace
- Storage TLS 1.2 enforced
- All 6 mandatory CAF tags present

### ❌ Gaps
- Hardcoded dummy tenant ID in Key Vault is a latent misconfiguration
- No VNet, NSG, or private endpoints — all resources publicly accessible
- No compute cluster — training compute security posture unknown
- No ACR resource (relies on AML-managed default registry)

---

## Cost Optimization

### ✅ Compliant
- Log Analytics on PerGB2018
- Standard LRS storage (cost-appropriate for sandbox)
- No over-provisioned resources

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No compute cluster with scale-to-zero — training costs uncontrolled

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on AML workspace streaming to Log Analytics
- Application Insights wired to workspace
- All 6 CAF tags present
- Key Vault RBAC authorization mode

### ❌ Gaps
- Hardcoded dummy tenant ID in Key Vault is an operational risk
- No compute cluster or instance deployed — workspace cannot run experiments

---

## Performance Efficiency

### ✅ Compliant
- AML workspace with Application Insights for experiment telemetry

### ❌ Gaps
- No compute cluster defined — training and inference not provisioned
- No scale-to-zero configuration
- No ACR defined for custom container environments
- No throughput monitoring for experiments

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Hardcoded dummy tenant ID | Replace `00000000-0000-0000-0000-000000000000` with `data.azurerm_client_config.current.tenant_id` |
| High | No compute cluster | Add `azurerm_machine_learning_compute_cluster` with scale-to-zero (`min_node_count = 0`) |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network isolation | Add VNet, subnets, and private endpoints for workspace, Storage, and Key Vault |
| Low | No ACR | Add `azurerm_container_registry` (Standard SKU) and wire to AML workspace |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. Tenant ID bug and missing compute cluster are the most critical gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The hardcoded dummy tenant ID (`00000000-0000-0000-0000-000000000000`) in Key Vault is the same pattern-wide bug present in `ai-ml/azure-ai-foundry`. Fix both patterns by using `data.azurerm_client_config.current.tenant_id`.
- Without a compute cluster, the AML workspace is a shell — the pattern needs a `azurerm_machine_learning_compute_cluster` with scale-to-zero to be deployable.
