# CAF Assessment — Azure OpenAI Embeddings

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/azure-openai-embeddings/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/understand-embeddings
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 17/28 checks passed (~61%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on OpenAI account
- Diagnostic settings to Log Analytics
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet, NSG, or private endpoints — OpenAI and Storage publicly accessible
- No availability zone or multi-region deployment for embedding workloads
- Storage account missing diagnostic settings

---

## Security

### ✅ Compliant
- System-assigned managed identity on OpenAI account
- Storage TLS 1.2 enforced
- Diagnostic settings (allLogs + AllMetrics) on OpenAI to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoints
- No Key Vault — no credential or secret management
- Storage account missing diagnostic settings
- No network ACL deny on OpenAI account

---

## Cost Optimization

### ✅ Compliant
- Standard SKU OpenAI account
- text-embedding-3-large model deployment capacity variable-driven
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No token quota or usage alert on embedding model deployment

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on OpenAI account
- Log Analytics workspace always deployed
- All 6 CAF tags present

### ❌ Gaps
- Storage account has no diagnostic settings despite Log Analytics workspace being deployed

---

## Performance Efficiency

### ✅ Compliant
- text-embedding-3-large model (latest generation, highest quality)
- Embedding capacity (TPM) variable-driven
- System-assigned identity enables direct RBAC access to downstream services

### ❌ Gaps
- No VNet/PE — embedding API calls traverse public internet
- No rate limiting or APIM gateway for throughput management
- No caching layer for repeated identical embedding requests

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No network isolation | Add VNet, subnet, private endpoint for OpenAI; set `network_acls { default_action = "Deny" }` |
| Medium | Storage missing diagnostics | Add `azurerm_monitor_diagnostic_setting` for Storage blob service |
| Medium | No Key Vault | Add `azurerm_key_vault` with RBAC authorization for API key management |
| Low | No APIM | Add `azurerm_api_management` for rate limiting, caching, and token quota enforcement |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~61% | Initial assessment. Good observability; network isolation and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- text-embedding-3-large is the correct model choice — this is the most capable embedding model and aligns with the MODEL_INVENTORY.md.
- For production embedding pipelines (e.g. RAG), consider combining this pattern with `ai-ml/ai-search-semantic` and adding APIM for quota management.
