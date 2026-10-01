# CAF Assessment — OpenAI Batch

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/openai-batch/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/batch
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 16/28 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on OpenAI account
- Storage containers separated for input and output batch workloads
- Diagnostic settings (Audit, RequestResponse, AllMetrics) on OpenAI to Log Analytics

### ❌ Gaps
- No VNet or private endpoints — OpenAI and Storage publicly accessible
- No cognitive deployment resource defined (model must be created manually)
- No RBAC role assignment between OpenAI identity and batch storage containers

---

## Security

### ✅ Compliant
- System-assigned managed identity enabled on OpenAI account
- Storage containers set to private access
- Storage TLS 1.2 enforced
- Diagnostic settings on OpenAI to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- No RBAC role assignment between OpenAI managed identity and Storage (no passwordless storage access)
- No VNet, NSG, or private endpoints
- No cognitive deployment defined — incomplete pattern
- No Key Vault for API key management
- OpenAI network ACL not set to Deny

---

## Cost Optimization

### ✅ Compliant
- Batch API uses 50% discount compared to real-time inference (inherent cost advantage)
- Storage Standard LRS (cost-appropriate)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No model deployment defined — capacity and costs unspecified

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on OpenAI (Audit, RequestResponse, AllMetrics)
- Log Analytics workspace always deployed
- All 6 CAF tags present

### ❌ Gaps
- No model deployment (`azurerm_cognitive_deployment`) — pattern is incomplete

---

## Performance Efficiency

### ✅ Compliant
- Separate input/output containers for batch pipeline stage separation
- Batch API provides up to 50% cost reduction for non-latency-sensitive workloads

### ❌ Gaps
- No model deployment defined — throughput capacity unspecified
- No lifecycle management on output container for processed batch results
- No RBAC wiring for OpenAI-to-storage access

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No model deployment | Add `azurerm_cognitive_deployment` for a batch-capable model (e.g. `gpt-4o-mini`) with appropriate capacity |
| High | No RBAC assignment | Add `azurerm_role_assignment` granting OpenAI system-assigned identity `Storage Blob Data Contributor` on batch storage account |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network isolation | Add VNet, subnet, private endpoints for OpenAI and Storage; set `network_acls { default_action = "Deny" }` |
| Low | No lifecycle policy | Add `azurerm_storage_management_policy` for Cool tiering of completed batch outputs |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. Pattern is functionally incomplete — missing model deployment and OpenAI-to-storage RBAC assignment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The missing `azurerm_cognitive_deployment` resource is the most critical gap — without it, the pattern cannot run batch jobs.
- The missing RBAC assignment between OpenAI identity and Storage means batch jobs would need API key auth — add the role assignment alongside the deployment.
- OpenAI Batch API is an excellent cost optimization for offline processing workloads — the pattern concept is sound, the implementation just needs to be completed.
