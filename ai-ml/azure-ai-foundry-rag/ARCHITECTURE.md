# Architecture Decision Record — Azure AI Foundry RAG with Azure AI Search

## Status
Implemented — Updated 2025

> ℹ️ **Model Updates**: This pattern uses `gpt-4o` for generation. For embeddings, `text-embedding-3-large` is now recommended over `text-embedding-ada-002` — it delivers higher retrieval accuracy at lower cost. Update the `openai_deployments` variable to switch embedding models.
>
> **Inference SDK**: Use `azure-ai-inference` (Azure AI Inference SDK) for production RAG orchestration. Install: `pip install azure-ai-inference`. Legacy `openai` SDK clients continue to work via the OpenAI-compatible endpoint.

## Context

Retrieval-Augmented Generation (RAG) augments large language model responses with relevant information retrieved from an enterprise knowledge base. Without grounding, LLMs hallucinate or produce stale answers. This architecture establishes a durable, production-grade RAG foundation using Azure AI Search for retrieval and Azure OpenAI for generation.

## Architecture Diagram

```
                     ┌──────────────────────────────────────────────────┐
                     │            RAG Query Pipeline                    │
                     │                                                  │
  ┌────────┐         │  1. Embed query (Ada-002)                       │
  │ Client │────────▶│  2. Vector search (HNSW ANN)                    │
  └────────┘         │  3. Hybrid fusion (vector + BM25 keyword)       │
                     │  4. Semantic rerank (cross-encoder)             │
                     │  5. Build prompt (system + chunks + query)      │
                     │  6. GPT-4o completion                           │
                     │  7. Return grounded answer + citations          │
                     └──────────────────────────────────────────────────┘

                     ┌──────────────────────────────────────────────────┐
                     │           Document Ingestion Pipeline            │
                     │                                                  │
  ┌──────────┐        │  1. Upload to Storage (documents/)              │
  │ Source   │──────▶│  2. Chunk with overlap                          │
  │ Documents│        │  3. Embed each chunk (Ada-002)                  │
  └──────────┘        │  4. Index in AI Search (content + vector)      │
                     └──────────────────────────────────────────────────┘

  ┌─────────────────────────────────────────────────────────────────────┐
  │                    Azure AI Search                                  │
  │                                                                     │
  │  Index Schema:                                                      │
  │  ┌────────────────┐  ┌─────────────────────┐  ┌────────────────┐  │
  │  │  Keyword field │  │  Vector field        │  │  Metadata     │  │
  │  │  content (BM25)│  │  contentVector (1536)│  │  title/source │  │
  │  └────────────────┘  └─────────────────────┘  └────────────────┘  │
  │                                                                     │
  │  Search modes:                                                      │
  │  • Pure vector (ANN — HNSW)                                        │
  │  • Hybrid (RRF fusion of vector + keyword)   ← recommended        │
  │  • Semantic (cross-encoder reranking over top-50 hybrid results)  │
  └─────────────────────────────────────────────────────────────────────┘
```

## Design Decisions

### AD-001: Hybrid Search as Default Retrieval Mode

**Decision**: Use hybrid search (vector + BM25 keyword fusion via Reciprocal Rank Fusion) as the default retrieval strategy.

**Rationale**: Hybrid search consistently outperforms pure vector or pure keyword search on enterprise document corpora. Vector search excels at semantic similarity; keyword search excels at exact term matching (product codes, names, acronyms). Hybrid fusion combines both.

**Consequences**: Requires AI Search `standard` tier or higher (free/basic lack vector support). Higher cost than basic keyword search.

### AD-002: Semantic Ranker as Optional Layer

**Decision**: Deploy with semantic search capability but default to `free` tier (1000 requests/month).

**Rationale**: Semantic ranking uses a cross-encoder to re-rank the top-50 hybrid results. It significantly improves precision but at additional cost. Free tier is sufficient for development; `standard` semantic enables unlimited reranking.

**Consequences**: Production workloads should upgrade to `standard` semantic search. The `free` tier will throttle under load.

### AD-003: Ada-002 for Embeddings

**Decision**: Use `text-embedding-ada-002` (1536 dimensions) for all document and query embeddings.

**Rationale**: Ada-002 is the recommended embedding model for Azure AI Search integration. It provides a good accuracy/cost trade-off. The 1536-dimension vectors are natively supported by AI Search HNSW indexes.

**Consequences**: All indexed content must be re-embedded if switching to a newer embedding model (e.g., `text-embedding-3-large`). Plan re-indexing capacity during model upgrades.

### AD-004: Azure Functions for RAG Orchestration

**Decision**: Deploy an optional Azure Functions app as the RAG orchestration layer.

**Rationale**: Functions provide a stateless, serverless orchestration layer that can handle HTTP triggers, timer-based ingestion, and event-based processing. Consumption plan keeps dev costs near zero. The managed identity flows through to all downstream services.

**Consequences**: Cold start latency (~1–3s) on Consumption plan. Use Premium plan for latency-sensitive production workloads. Functions V2 Python model is recommended.

### AD-005: Storage-Based Document Staging

**Decision**: Two-container storage layout — `documents/` (raw) and `chunks/` (processed).

**Rationale**: Separating raw and processed content enables reprocessing without re-upload, supports auditing of original vs. chunked content, and allows independent lifecycle policies (raw docs kept longer, chunks can be regenerated).

**Consequences**: Ingestion pipelines must write to both containers. Storage costs are roughly doubled compared to a single-container approach.

### AD-006: User-Assigned Managed Identity

**Decision**: Single user-assigned managed identity with RBAC for all service authentication.

**Rationale**: Eliminates API keys and connection strings from configuration. Allows the same identity to be used across Functions, AI Hub, and future services without re-configuration.

**Consequences**: RBAC propagation delay of 1–5 minutes after deployment. First requests may return 403 until roles propagate.

## Retrieval Quality Tuning

### Chunking Strategy

| Strategy | Chunk Size | Overlap | Best For |
|----------|-----------|---------|---------|
| Fixed | 512 tokens | 50 tokens | Uniform documents |
| Sentence | Variable | 1 sentence | Conversational content |
| Paragraph | Variable | 0 | Structured documents |
| Hierarchical | Parent+child | — | Long documents with sections |

Recommended: **Fixed 512-token chunks with 50-token overlap** as starting point.

### Retrieval Parameters

```python
search_results = client.search(
    search_text=query,          # keyword component
    vector_queries=[{
        "kind": "vector",
        "vector": query_embedding,
        "fields": "contentVector",
        "k_nearest_neighbors": 50
    }],
    query_type="semantic",
    semantic_configuration_name="semantic-config",
    top=5                       # return top 5 after reranking
)
```

## Security Architecture

| Layer | Control |
|-------|---------|
| Identity | Managed Identity — no static credentials |
| Data at rest | Storage Server-Side Encryption (AES-256) |
| Data in transit | TLS 1.2 minimum |
| Access | RBAC least-privilege roles |
| Audit | OpenAI + Search + Storage diagnostic logs |
| Key management | Key Vault with purge protection |

## Operational Considerations

### Index Lifecycle

- Re-index when adding new documents or changing chunking strategy
- Use AI Search indexers with incremental change detection for automated ingestion
- Monitor index storage: `standard` includes 25 GB; scale partitions for more

### Monitoring Queries (KQL)

```kusto
// OpenAI token usage trend
AzureDiagnostics
| where ResourceType == "ACCOUNTS" and Category == "RequestResponse"
| summarize TotalTokens = sum(toint(properties_s.usage.total_tokens)) by bin(TimeGenerated, 1h)
| render timechart

// AI Search latency
AzureDiagnostics
| where ResourceType == "SEARCHSERVICES"
| summarize avg(DurationMs) by bin(TimeGenerated, 5m)
| render timechart
```

### Cost Optimisation

- Cache frequent query embeddings to reduce Ada-002 token spend
- Use GPT-4o-mini for response synthesis when document context is short
- AI Search `free` tier for early prototyping (no vector support — switch early)
- Enable AI Search compression (scalar quantization) to reduce vector index size by 75%

## References

- [RAG solution design and evaluation guide](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/rag-solution-design-and-evaluation-guide)
- [Azure AI Search vector search](https://learn.microsoft.com/en-us/azure/search/vector-search-overview)
- [Hybrid search](https://learn.microsoft.com/en-us/azure/search/hybrid-search-overview)
- [Semantic ranking](https://learn.microsoft.com/en-us/azure/search/semantic-search-overview)
- [Azure OpenAI embeddings](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/understand-embeddings)

---
*Made with IBM Bob — Azure Architecture Accelerator*
