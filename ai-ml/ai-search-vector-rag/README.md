# Azure AI Search Semantic + Vector RAG

## Summary

Implements the [Azure AI Search Semantic + Vector RAG](https://learn.microsoft.com/en-us/azure/search/retrieval-augmented-generation-overview) pattern — Azure AI Search with semantic ranking and vector search capabilities, paired with Azure OpenAI embeddings (text-embedding-3-large) and GPT-4o completion for Retrieval-Augmented Generation (RAG).

The optional document-image workflow adds managed image extraction, projection and retrieval for PDF figures. It includes a reproducible source document and local integration tests. [Document image serving](image-serving/README.md)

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

Search capacity depends on service tier, replicas, partitions and semantic usage. The base model deployments are text-embedding-3-large and GPT-4o. Standard image extraction adds document analysis, model inference, Blob transactions and storage. Estimate the intended region and deployment size before using Azure. [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/)

## Known Gaps

- The baseline leaves the application index to the caller. The optional image workflow installs a Blob knowledge source that generates the data source, skillset, indexer and index. [Document image serving](image-serving/README.md)
- Private endpoint for Search and OpenAI not included
