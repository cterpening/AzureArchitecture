# CAF Assessment — OpenAI Assistants

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/openai-assistants/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/openai/assistants-quickstart
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 19/30 checks passed (~63%)

---

## Reliability

### ✅ Compliant
- OpenAI system-assigned managed identity with Storage Blob Data Contributor RBAC
- Both GPT-4o and text-embedding-3-large deployed
- Diagnostic settings with retention policy on OpenAI to Log Analytics

### ❌ Gaps
- No VNet or private endpoints — OpenAI and Storage publicly accessible
- OpenAI network ACL defaults to Allow
- No availability zone or multi-region deployment

---

## Security

### ✅ Compliant
- OpenAI system-assigned managed identity granted Storage Blob Data Contributor RBAC (no shared keys to assistant file storage)
- Storage containers set to private access
- Storage TLS 1.2 enforced
- Comprehensive diagnostic settings (Audit, RequestResponse, Trace, AllMetrics) on OpenAI with retention
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoints
- OpenAI network ACL defaults to Allow (no deny rule)
- No Key Vault — API keys and secrets unmanaged
- Storage account has no diagnostic settings

---

## Cost Optimization

### ✅ Compliant
- Both model capacities variable-driven (`gpt_deployment_capacity`, `embedding_deployment_capacity`)
- Storage uses Standard LRS (cost-appropriate)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No token quota or usage alert on either model deployment

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostic settings on OpenAI (Audit, RequestResponse, Trace, AllMetrics)
- Log Analytics workspace always deployed
- RBAC role assignment (no storage key dependency) explicitly in code
- All 6 CAF tags present

### ❌ Gaps
- Storage account missing diagnostic settings

---

## Performance Efficiency

### ✅ Compliant
- Both GPT-4o (reasoning) and text-embedding-3-large (embedding) deployed together
- Model capacities independently variable-driven
- Managed identity avoids auth overhead on storage operations
- Separate storage containers for assistant file isolation

### ❌ Gaps
- No APIM gateway for rate limiting or token quota enforcement across multiple consumers
- No caching layer for repeated identical assistant interactions

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — dual model deployment (GPT-4o + embeddings) can be expensive |
| High | No network isolation | Add VNet, subnet, private endpoints for OpenAI and Storage; set `network_acls { default_action = "Deny" }` |
| Medium | No Key Vault | Add `azurerm_key_vault` with RBAC authorization for API key management |
| Medium | Storage missing diagnostics | Add `azurerm_monitor_diagnostic_setting` for Storage blob service |
| Low | No APIM | Add `azurerm_api_management` for multi-consumer rate limiting |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% | Initial assessment. Strong RBAC and diagnostic coverage on OpenAI; network isolation and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The diagnostic retention policy on OpenAI (Audit, RequestResponse, Trace) is one of the most complete diagnostic configurations in the AI/ML group.
- The RBAC storage assignment (managed identity → Blob Data Contributor) correctly eliminates storage key dependency — this is the recommended pattern for all OpenAI-to-storage integrations.
