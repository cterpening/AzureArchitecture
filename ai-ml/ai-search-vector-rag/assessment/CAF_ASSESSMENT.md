# CAF Assessment — Azure AI Search Vector RAG

**Last assessed:** 2026-09-29
**Pattern:** `ai-ml/ai-search-vector-rag/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/rag-solution-design-and-evaluation-guide
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/8 |
| Security | ✅ Compliant | 7/8 |
| Cost Optimization | ⚠️ Partial | 3/7 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ⚠️ Partial | 3/6 |

**Overall:** ⚠️ Partial — 23/36 checks passed (~64%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on all resources
- Diagnostic settings present
- Key Vault for secret management
- RBAC role assignments configured

### ❌ Gaps
- No availability zone configuration on AI Search (Standard tier supports zones)
- AI Search replica count set to 1 — no redundancy
- No geo-replication for AI Search index
- Single-region deployment — no failover path documented

---

## Security

### ✅ Compliant
- System-assigned managed identity on OpenAI, AI Search, Storage, Function App
- RBAC role assignments (Search Index Contributor, Storage Blob Data Reader, Cognitive Services User)
- Key Vault present
- All 6 mandatory CAF tags with defaults
- Diagnostic settings on all major resources
- Network ACLs on OpenAI account

### ❌ Gaps
- No private endpoints on AI Search or Storage (all public network access)

---

## Cost Optimization

### ✅ Compliant
- AI Search SKU configurable (default Standard)
- OpenAI capacity variable-driven
- Storage account uses LRS (cost-optimised for non-prod)

### ❌ Gaps
- No budget alert configured
- No AI Search partition/replica scaling guidance
- No token consumption monitoring / cost alert on OpenAI
- AI Search Standard tier may be over-provisioned for sandbox use

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on OpenAI, AI Search, Storage, Function App
- Log Analytics workspace
- Application Insights on Function App
- All 6 CAF tags present
- README and ARCHITECTURE.md present

### ❌ Gaps
- No alert rules for search latency or query failures

---

## Performance Efficiency

### ✅ Compliant
- AI Search Standard tier supports semantic ranking and vector search
- OpenAI capacity configurable
- Function App on Consumption plan (auto-scales)

### ❌ Gaps
- AI Search replica count = 1 (no read scale-out)
- No caching layer for repeated queries
- No index partition strategy documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No private endpoints | Add `azurerm_private_endpoint` for AI Search and Storage; add `public_network_access_enabled = false` |
| High | AI Search replica = 1 | Set `replica_count = 2` minimum for production guidance |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No monitor alerts | Add metric alerts for search latency and OpenAI throttling |
| Low | No AZ config | Document zone-redundant AI Search configuration (requires Standard2+) |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~64% | Initial assessment. No IaC changes — gaps documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
