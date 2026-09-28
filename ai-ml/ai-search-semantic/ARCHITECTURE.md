# Architecture: Azure AI Search (Semantic)

## Design Decisions

### Semantic Ranker
Semantic ranking applies language-model re-ranking on top of BM25 text search results. It requires Standard SKU or higher. The `free` semantic tier provides 1,000 queries/month; the `standard` tier is needed for production volumes.

### System-Assigned Identity
The search service uses its system-assigned managed identity to authenticate to blob storage, eliminating stored credentials in indexer data source connection strings.

### Standard SKU Selection
Standard SKU supports up to 50 GB per partition and up to 3 replicas/12 partitions for scale. For RAG workloads requiring vector search, Standard2 or Standard3 may be needed for larger index sizes.

## Component Diagram

```
┌──────────────────────────────────────────────────────────────────┐
│ Azure AI Search (srch-srch-dev)                                   │
│   SKU: standard   replicas: 1   partitions: 1                    │
│   ├─ System Identity ────────────────────────────────────────┐   │
│   │                                                          │   │
│   ├─ Indexes                                                 │   │
│   │   └─ my-index                                            │   │
│   │       ├─ fields: [title, content, url, ...]             │   │
│   │       ├─ semantic config: { titleField, contentFields }  │   │
│   │       └─ vectorSearch: { profiles, algorithms }         │   │
│   │                                                          │   │
│   ├─ Indexers                                                │   │
│   │   └─ blob-indexer → Data Source (Blob) ─────────────────┘   │
│   │                         │ RBAC: Storage Blob Data Reader     │
│   │                         ▼                                    │
│   │                 Storage Account (stsrchdev)                  │
│   │                   Container: documents                       │
│   │                                                              │
│   └─ Semantic Ranker (BM25 + language model re-ranking)         │
└──────────────────────────────────────────────────────────────────┘
```

## Query Pipeline

```
Client Query
   │
   ▼
[BM25 Text Retrieval] → top 50 candidates
   │
   ▼
[Optional: Vector Retrieval] → merged candidates (RRF)
   │
   ▼
[Semantic Ranker] → re-scores using cross-encoder language model
   │
   ▼
[Response] with @search.rerankerScore and semantic captions/answers
```

## Security Architecture

| Control | Implementation |
|---|---|
| Storage access | Managed Identity (Storage Blob Data Reader RBAC) |
| Query auth | API key (rotate regularly) or RBAC (`Search Index Data Reader`) |
| Network | Public (default); restrict with Private Endpoint in production |
| Encryption | AES-256 at rest; TLS 1.2+ in transit |
| CAF tagging | All 6 mandatory tags applied |

## Scalability

- **Replicas**: add replicas for query throughput (up to 12)
- **Partitions**: add partitions for index capacity (up to 12; requires Standard2/3)
- **Sharding**: automatic within partitions; no manual shard management

## RAG Integration Pattern

```
User Question
   ↓
Azure AI Search (hybrid: BM25 + vector + semantic ranker)
   ↓
Top-K retrieved chunks (with semantic captions)
   ↓
Azure OpenAI (GPT-4o) — prompt + context
   ↓
Grounded Answer
```
