# Architecture — Azure AI Search Semantic + Vector RAG

## RAG Architecture

```
User Query
    │
    ▼ Embed (ada-002)
┌──────────────────────────────────────────────┐
│  Azure AI Search                             │
│  - Semantic ranking (BM25 + semantic rerank) │
│  - Vector search (HNSW, cosine similarity)   │
│  - Hybrid: keyword + vector fusion           │
└────────────────────┬─────────────────────────┘
                     │ Top-K chunks retrieved
                     ▼
┌──────────────────────────────────────────────┐
│  Azure OpenAI GPT-4                          │
│  Prompt: system + retrieved chunks + query   │
│  → Grounded natural language response        │
└──────────────────────────────────────────────┘
```

## Indexing Pipeline

```
Documents (PDF, DOCX, TXT)
in Storage documents container
         │
         ▼ Blob Indexer
┌────────────────────────────┐
│  AI Search Skillset        │
│  1. Document cracking      │
│  2. Text chunking          │
│  3. Embedding (ada-002)    │
│  4. Semantic metadata      │
└────────────────────────────┘
         │
         ▼
    AI Search Index
    (text + vector fields)
```

## Search Modes

| Mode | Description | Best For |
|---|---|---|
| Full-text (BM25) | Keyword scoring | Exact term matching |
| Semantic | ML-reranked BM25 | Conceptual relevance |
| Vector | HNSW nearest-neighbor | Semantic similarity |
| Hybrid | Reciprocal Rank Fusion | Best recall, balanced |

## Security Design

| Control | Implementation |
|---|---|
| Storage access | Search MI → Storage Blob Data Reader RBAC |
| API keys | Stored in Key Vault; RBAC Secrets User on app identities |
| Network | Public for dev; add Private Endpoint for prod |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.

The opt-in document-image workflow grants the Search identity separate source-read, image-projection and Foundry-inference permissions. A reader can retrieve a grounded answer and download an extracted PNG or JPEG from the dedicated private asset account. [Managed image processing and retrieval](image-serving/README.md)
