# Architecture — Azure AI Search Semantic + Vector RAG

## Baseline RAG application design

The infrastructure provisions the Search service and regional model deployments. The following diagrams show the application pipeline an operator can build on those resources.

```
User Query
    │
    ▼ Embed (text-embedding-3-large)
┌──────────────────────────────────────────────┐
│  Azure AI Search                             │
│  - Semantic ranking (BM25 + semantic rerank) │
│  - Vector search (HNSW, cosine similarity)   │
│  - Hybrid: keyword + vector fusion           │
└────────────────────┬─────────────────────────┘
                     │ Top-K chunks retrieved
                     ▼
┌──────────────────────────────────────────────┐
│  Azure OpenAI GPT-4o                         │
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
│  3. Embedding (3-large)    │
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
| API keys | Terraform stores the OpenAI and Search keys in Key Vault. Bicep provisions the vault. The image and file-metadata clients use Entra credentials. |
| Network | Public for dev; add Private Endpoint for prod |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.

The opt-in document-image workflow grants the Search identity separate source-read, image-projection and Foundry-inference permissions. A reader can retrieve a grounded answer and download an extracted PNG or JPEG from the dedicated private asset account. [Managed image processing and retrieval](image-serving/README.md)

The optional file-metadata workflow uses two managed-identity indexers. A canonical blob URL joins file content and author with type and business-impact fields from Table Storage, producing a single document for filtered search. [File content and metadata workflow](metadata/README.md)
