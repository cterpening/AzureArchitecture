# Architecture Decision Record — Azure AI Foundry Agent Service Baseline

## Status
Implemented

## Context

Modern AI applications increasingly require multi-agent orchestration where specialised agents collaborate to answer complex queries. Azure AI Foundry provides a managed platform for building, deploying, and monitoring such agents. This pattern establishes the foundational infrastructure to host AI agents securely, with:

- Azure OpenAI as the LLM backbone (GPT-4o for reasoning, Ada-002 for embeddings)
- Azure AI Search for grounding agents with enterprise data (RAG pattern)
- Azure AI Hub as the management/governance plane
- AI Projects as isolated workspaces for individual agent workloads

## Architecture Diagram

```
                    ┌─────────────────────────────────────────────────────────┐
                    │              Azure AI Foundry Hub                       │
                    │                                                         │
  ┌──────────┐      │  ┌─────────────┐    ┌─────────────┐                   │
  │ Client   │──────┼─▶│  AI Project │    │  AI Project │  (multi-tenant)   │
  │ Apps /   │      │  │  Agent WL A │    │  Agent WL B │                   │
  │ API GW   │      │  └──────┬──────┘    └──────┬──────┘                   │
  └──────────┘      │         │                  │                           │
                    └─────────┼──────────────────┼───────────────────────────┘
                              │                  │
              ┌───────────────▼──────────────────▼──────────────┐
              │              Azure OpenAI Service                │
              │                                                  │
              │  ┌──────────────┐  ┌──────────────┐             │
              │  │  GPT-4o      │  │  GPT-4o-mini │             │
              │  │  (reasoning) │  │  (fast/cheap)│             │
              │  └──────────────┘  └──────────────┘             │
              │  ┌──────────────────────────────────┐           │
              │  │  text-embedding-ada-002           │           │
              │  │  (vector embeddings)              │           │
              │  └──────────────────────────────────┘           │
              └──────────────────────────────────────────────────┘
                              │
              ┌───────────────▼────────────────────────────────┐
              │           Azure AI Search                       │
              │  • Vector index (embeddings from Ada-002)       │
              │  • Semantic ranker                              │
              │  • Hybrid search (vector + keyword)            │
              └────────────────────────────────────────────────┘

  Supporting Infrastructure
  ┌──────────────┐  ┌──────────────┐  ┌─────────────────────────┐
  │  Key Vault   │  │   Storage    │  │  Log Analytics +        │
  │  RBAC-only   │  │  TLS 1.2+   │  │  Application Insights   │
  └──────────────┘  └──────────────┘  └─────────────────────────┘

  Identity & Access
  ┌────────────────────────────────────────────────────────────────┐
  │  User-Assigned Managed Identity (no secrets)                   │
  │  Role Assignments:                                             │
  │  • Cognitive Services OpenAI User → OpenAI                    │
  │  • Search Index Data Contributor  → AI Search                 │
  │  • Search Service Contributor     → AI Search                 │
  │  • Storage Blob Data Contributor  → Storage                   │
  │  • Key Vault Secrets User         → Key Vault                 │
  └────────────────────────────────────────────────────────────────┘
```

## Design Decisions

### AD-001: Azure AI Hub as Management Plane

**Decision**: Use `azurerm_machine_learning_workspace` with Hub kind for the AI Foundry management plane.

**Rationale**: Azure AI Foundry uses the Azure Machine Learning workspace API under the hood. The Hub provides governance across multiple AI Projects (child workspaces), enabling shared resources (OpenAI, Search, Storage) to be centrally managed while individual teams work in isolated Projects.

**Consequences**: All AI Projects inherit the Hub's identity and linked services. Resource costs are aggregated at the Hub level.

### AD-002: User-Assigned Managed Identity for All Auth

**Decision**: Single user-assigned managed identity with RBAC assignments to all services.

**Rationale**: Eliminates connection strings and API keys from configuration. Meets Zero Trust principle of "assume breach" — no long-lived credentials to rotate or leak. Enables central audit of all service-to-service calls.

**Consequences**: Role assignment propagation may take 1–5 minutes after deployment. First invocation may return 403 until RBAC propagates.

### AD-003: Multi-Model Deployment Strategy

**Decision**: Deploy GPT-4o (reasoning), GPT-4o-mini (cost-optimised fast tasks), and text-embedding-ada-002 (embeddings) by default.

**Rationale**: Agents need different models for different sub-tasks. Routing to mini models for simple classification/routing decisions reduces token costs significantly. Embeddings are required for the RAG pipeline.

**Consequences**: Each deployment consumes quota (TPM). Organisations with limited quota may need to reduce `capacity` values.

### AD-004: Azure AI Search as Grounding Store

**Decision**: Azure AI Search co-deployed with the AI Foundry Hub.

**Rationale**: Agent grounding with enterprise data requires a vector/hybrid search engine. AI Search integrates natively with AI Foundry, supports both vector (ANN) and BM25 keyword search, and has a semantic ranker.

**Consequences**: AI Search `basic` tier supports a single replica. Production workloads should use `standard` or higher with 2+ replicas.

### AD-005: Key Vault RBAC Authorization

**Decision**: Key Vault uses RBAC authorization (`enable_rbac_authorization = true`) instead of access policies.

**Rationale**: RBAC authorization aligns with the Zero Trust model, provides uniform authorization via Azure AD, and enables Conditional Access policies on vault access.

**Consequences**: Any existing deployments using access policies must be migrated. Requires Azure AD Premium for Conditional Access.

### AD-006: Optional Container Registry

**Decision**: Container Registry is optional (`enable_acr = false` by default).

**Rationale**: Not all agent workloads use custom container images. The Hub natively supports built-in agent runtimes. ACR is only needed when teams bring custom code containers.

**Consequences**: Teams needing custom agent images must set `enable_acr = true`. Basic SKR has limited geo-replication; upgrade to Premium for multi-region scenarios.

## Security Architecture

### Threat Model (STRIDE)

| Threat | Control |
|--------|---------|
| Spoofing | Managed Identity — no credentials to steal |
| Tampering | Key Vault purge protection, Storage versioning |
| Repudiation | OpenAI + Search diagnostic logs → Log Analytics |
| Info Disclosure | No public blob access; private endpoints recommended for prod |
| Denial of Service | OpenAI TPM limits per deployment |
| Elevation of Privilege | Least-privilege RBAC roles; no Owner/Contributor assigned |

### RBAC Assignment Summary

| Identity | Resource | Role | Purpose |
|----------|----------|------|---------|
| User Identity | Azure OpenAI | Cognitive Services OpenAI User | Invoke model endpoints |
| User Identity | AI Search | Search Index Data Contributor | Read/write index documents |
| User Identity | AI Search | Search Service Contributor | Manage index schema |
| User Identity | Storage | Storage Blob Data Contributor | Read/write artifacts |
| User Identity | Key Vault | Key Vault Secrets User | Read secrets |

## Operational Considerations

### Scaling

- **OpenAI TPM**: Increase `capacity` per deployment in `openai_deployments` variable
- **AI Search**: Upgrade to `standard` SKU for production; increase replica/partition counts
- **Agents**: Horizontal scaling via AI Projects — add additional Projects per team/workload

### Cost Optimisation

- Use GPT-4o-mini for routing, classification, and simple tasks
- Set per-deployment TPM quotas to prevent runaway costs
- Enable AI Search semantic ranker only when answer quality justifies the premium
- Use `basic` Storage LRS for dev/test; upgrade to GRS for production

### Monitoring

All resources emit diagnostic data to the Log Analytics workspace:

- OpenAI: API request logs, token usage metrics
- AI Hub: workspace activity, experiment runs
- Storage: transaction logs
- Key Vault: audit logs

Recommended alerts:
- OpenAI token usage > 80% of quota
- Key Vault access denied > 0 events
- Storage unauthorized access attempts

### Disaster Recovery

- **OpenAI**: Deploy to secondary region using PTU (Provisioned Throughput Units) for SLA-backed DR
- **AI Search**: Standard+ SKU supports zone redundancy; enable geo-replication for cross-region DR
- **Key Vault**: Enable geo-replication via paired region soft-delete and backup policies
- **Storage**: Use `Standard_GRS` in production for cross-region redundancy

## References

- [Azure AI Foundry Architecture](https://learn.microsoft.com/en-us/azure/ai-foundry/concepts/architecture)
- [AI Hub and Projects](https://learn.microsoft.com/en-us/azure/ai-foundry/concepts/ai-resources)
- [Azure AI Agent Service](https://learn.microsoft.com/en-us/azure/ai-services/agents/)
- [CAF AI/ML Landing Zone](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/ai-machine-learning-resource-organization)
- [Zero Trust for AI workloads](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/secure-ai-workloads)

---
*Made with IBM Bob — Azure Architecture Accelerator*
