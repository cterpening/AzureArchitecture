# CAF Assessment — Azure AI Foundry Agent Service Baseline

**Last assessed:** 2026-09-29
**Pattern:** `ai-ml/azure-ai-foundry-agent-baseline/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone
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
- System-assigned managed identity
- RBAC for all AI Foundry, OpenAI, Storage, and Key Vault operations
- Diagnostic settings comprehensive
- Key Vault for agent secrets and tool credentials
- AI Foundry Hub + Project structure with versioned agents

### ❌ Gaps
- No availability zones on any resources
- No OpenAI PTU (provisioned throughput) for production SLA
- No agent failover to secondary OpenAI endpoint
- No retry policy configured for agent tool calls

---

## Security

### ✅ Compliant
- System-assigned managed identity
- RBAC across all data plane operations
- Key Vault with RBAC, soft delete, purge protection
- All 6 mandatory CAF tags including `DataClassification`
- Diagnostic settings on OpenAI, Storage, Key Vault, AI Foundry
- Network ACLs on OpenAI

### ❌ Gaps
- No private endpoints (agents connect to tools over public internet)

---

## Cost Optimization

### ✅ Compliant
- Model deployments variable-driven (rev B — `gpt-4o 2024-11-20`, `gpt-4o-mini`, `text-embedding-3-large`)
- Capacity variable-driven per deployment
- gpt-4o-mini included for cost-sensitive agent tasks
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert (agents can make many tool calls; costs accumulate quickly with autonomous workflows)
- No token consumption monitoring alert
- No guidance on when to use gpt-4o vs gpt-4o-mini for agent steps

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings across all resources
- Application Insights for agent trace logging
- All 6 CAF tags with defaults
- AI Foundry project for agent versioning and evaluation
- README and ARCHITECTURE.md present

---

## Performance Efficiency

### ✅ Compliant
- gpt-4o-mini for lightweight agent steps (15× cheaper, lower latency)
- Capacity TPM configurable per model deployment
- AI Foundry evaluation framework for agent quality tracking

### ❌ Gaps
- No PTU deployment option documented for high-throughput agents
- No concurrent agent execution limit documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — autonomous agents can run up large bills quickly |
| High | No private endpoints | Add private endpoints for OpenAI, Storage; disable public access |
| High | No token alert | Add Log Analytics query alert for token consumption rate anomalies |
| Medium | No AZ config | Document zone-redundant options in ARCHITECTURE.md |
| Medium | No PTU guidance | Add PTU vs Consumption guidance to README |
| Low | Agent step routing | Document gpt-4o vs gpt-4o-mini routing strategy for cost optimization |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 74% / 89% | Initial assessment. Model versions updated to rev B separately. No additional IaC changes — gaps in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
