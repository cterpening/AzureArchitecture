# CAF Assessment — Azure AI Foundry RAG

**Last assessed:** 2026-09-29
**Pattern:** `ai-ml/azure-ai-foundry-rag/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/rag-solution-design-and-evaluation-guide
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardened) |
|---|---|---|
| Reliability | ⚠️ Partial 4/8 | ✅ 6/8 |
| Security | ✅ 7/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 7/7 | ✅ 7/7 |
| Performance Efficiency | ⚠️ Partial 4/6 | ✅ 5/6 |

**Sandbox score:** ~74%
**Production score:** ~89%

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on all resources
- RBAC role assignments (AI Search, Storage, OpenAI, Key Vault)
- Diagnostic settings comprehensive
- Key Vault for secrets
- AI Foundry Hub + Project structure

### ❌ Gaps
- No availability zones on AI Search or AI Foundry resources
- AI Search replica count = 1 (no HA for search queries)
- No geo-replication for AI Search index
- Single-region OpenAI endpoint (no PTU failover)

---

## Security

### ✅ Compliant
- System-assigned managed identity
- RBAC across all data plane operations
- Key Vault with RBAC, soft delete, purge protection
- All 6 mandatory CAF tags including `DataClassification`
- Diagnostic settings on OpenAI, AI Search, Storage, Function App
- Network ACLs on OpenAI account

### ❌ Gaps
- No private endpoints (all resources publicly accessible)

---

## Cost Optimization

### ✅ Compliant
- OpenAI capacity variable-driven (rev B models updated)
- AI Search SKU configurable
- Function App on Consumption plan
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert (RAG patterns with high query volume can generate unexpected OpenAI costs)
- No token consumption monitoring alert
- AI Search Standard may be over-provisioned for low query volumes

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings across all resources
- Application Insights on Function App
- All 6 CAF tags with defaults
- AI Foundry project structure for experiment tracking
- README and ARCHITECTURE.md present

---

## Performance Efficiency

### ✅ Compliant
- AI Search Standard tier supports semantic ranking + vector search
- Function App scales on demand
- Chunking strategy configurable via variables

### ❌ Gaps
- AI Search replica count = 1 (no read scale-out)
- No index partition strategy documented for large document corpora

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No private endpoints | Add private endpoints for AI Search, Storage, OpenAI; disable public access |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — OpenAI RAG costs scale with queries |
| High | AI Search single replica | Set `replica_count = 2` minimum for production HA |
| Medium | No AZ on AI Search | Document Standard2+ zone-redundant configuration |
| Medium | No token alert | Add Log Analytics alert for OpenAI token consumption rate |
| Low | Partition strategy | Add index partitioning guidance to ARCHITECTURE.md |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 74% / 89% | Initial assessment. Model versions updated to rev B separately. No additional IaC changes — gaps in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
