# Azure AI Search Semantic + Vector RAG

## Summary

Implements the [Azure AI Search Semantic + Vector RAG](https://learn.microsoft.com/en-us/azure/search/retrieval-augmented-generation-overview) pattern — Azure AI Search with semantic ranking and vector search capabilities, paired with Azure OpenAI embeddings (text-embedding-3-large) and GPT-4o completion for Retrieval-Augmented Generation (RAG).

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/search/retrieval-augmented-generation-overview>
- **Article Title**: RAG and generative AI with Azure AI Search

## Category

`ai-ml`

## Status

✅ implemented

## Architecture Overview

- **Azure AI Search** (Standard) — semantic ranking enabled, system-assigned MI for indexer access
- **Azure OpenAI** — `text-embedding-3-large` (vector embeddings) + `gpt-4o` (RAG completion)
- **Storage Account** — `documents` container for document corpus (blob indexer source)
- **Key Vault** — stores OpenAI API key and Search admin key
- **RBAC** — Search MI has `Storage Blob Data Reader` on document corpus
- **Log Analytics** — Search OperationLogs for query and indexing telemetry

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| AI Search Service | `srch-<project>-<env>-<suffix>` | Standard, semantic enabled |
| Azure OpenAI | `oai-<project>-<env>-<suffix>` | Embeddings + GPT-4 |
| Storage Account | `stcorpus<project><suffix>` | Documents container |
| Key Vault | `kv-<project>-<suffix>` | RBAC mode |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Azure OpenAI access approved for the subscription
- Terraform ≥ 1.0, Azure CLI ≥ 2.50

## Usage — Terraform

```bash
cd ai-ml/ai-search-vector-rag
terraform init
terraform plan -var="project_name=myrag" -var="environment=dev"
terraform apply -var="project_name=myrag" -var="environment=dev"
```

## RAG Pipeline (Post-Deployment)

1. Upload documents to Storage `documents` container
2. Create AI Search index with vector field (3072 dimensions for the default output of text-embedding-3-large)
3. Create blob indexer with skillset (chunking + embedding)
4. Query: embed user question → vector search → retrieve chunks → GPT-4o completion

## Cost Considerations

- AI Search Standard: ~$250/month (1 replica, 1 partition)
- OpenAI ada-002: ~$0.10/million tokens
- OpenAI GPT-4: ~$0.03/1K input + $0.06/1K output tokens

## Known Gaps

- AI Search index definition not configured — deploy via REST API or SDK
- Skillset and indexer pipeline not configured
- Private endpoint for Search and OpenAI not included
