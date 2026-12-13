# Azure AI Foundry RAG with Azure AI Search

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — Design and develop a RAG solution](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/rag/rag-solution-design-and-evaluation-guide)
> **Category**: AI & Machine Learning
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

This pattern deploys a production-ready **Retrieval-Augmented Generation (RAG)** solution using Azure OpenAI and Azure AI Search. It enables enterprise applications to ground LLM responses in organisational knowledge bases — combining vector search, semantic ranking, and hybrid BM25+vector retrieval with GPT-4o generation.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│ Resource Group: rg-<project>-<env>-<suffix>                             │
│                                                                         │
│  ┌─────────────────────┐                                                │
│  │  Azure Functions     │  RAG Orchestrator (Python)                    │
│  │  (optional)          │                                               │
│  └──────────┬──────────┘                                                │
│             │  1. Query embedding                                        │
│             │  2. Vector search                                          │
│             │  3. Semantic rerank                                        │
│             │  4. GPT-4o generation                                      │
│             │                                                            │
│  ┌──────────▼────────────────────────────────────────────────────┐     │
│  │              Azure AI Search (standard)                        │     │
│  │  • Vector index (ANN — HNSW algorithm)                         │     │
│  │  • Hybrid search (vector + BM25 keyword fusion)                │     │
│  │  • Semantic ranker (cross-encoder re-ranking)                  │     │
│  └──────────┬────────────────────────────────────────────────────┘     │
│             │                                                            │
│  ┌──────────▼────────────────────────────────────────────────────┐     │
│  │              Azure OpenAI                                      │     │
│  │  • gpt-4o (generation / chat completion)                       │     │
│  │  • text-embedding-3-large (document + query embeddings)        │     │
│  └───────────────────────────────────────────────────────────────┘     │
│                                                                         │
│  ┌──────────────────┐  ┌──────────────┐  ┌─────────────────────────┐  │
│  │  Storage Account  │  │  Key Vault   │  │  Log Analytics +        │  │
│  │  documents/chunks │  │  RBAC-only   │  │  Application Insights   │  │
│  └──────────────────┘  └──────────────┘  └─────────────────────────┘  │
│                                                                         │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │  User-Assigned Managed Identity — no secrets, RBAC only          │  │
│  └──────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
```

## RAG Pipeline Flow

```
Document Ingestion:
  Storage (documents/) → Chunker → Embedder (Ada-002) → AI Search index

Query:
  User query → Ada-002 embedding → AI Search (vector+keyword hybrid)
             → Semantic reranker → Top-K chunks
             → GPT-4o (system prompt + context + query) → Answer
```

## Resources Deployed

| Resource | Type | Purpose |
|----------|------|---------|
| Azure OpenAI | `azurerm_cognitive_account` | GPT-4o + Ada-002 embeddings |
| Azure AI Search | `azurerm_search_service` | Vector + hybrid + semantic index |
| Storage Account | `azurerm_storage_account` | Source docs + chunks |
| Key Vault | `azurerm_key_vault` | Secrets management |
| Azure Functions | `azurerm_linux_function_app` (optional) | RAG orchestration |
| App Insights | `azurerm_application_insights` | Telemetry |
| Log Analytics | `azurerm_log_analytics_workspace` | Centralized logs |
| User Identity | `azurerm_user_assigned_identity` | Secretless auth |

## CAF Compliance

- **Naming**: `oai-`, `srch-`, `st`, `kv-`, `func-`, `log-`, `appi-`, `id-`
- **Tagging**: 6 mandatory tags — `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- **Identity**: User-assigned managed identity — no connection strings
- **RBAC**: Cognitive Services OpenAI User, Search Index Data Contributor, Storage Blob Data Contributor
- **Key Vault**: RBAC auth + soft-delete + purge protection
- **Monitoring**: Diagnostic settings on OpenAI, AI Search, Storage → Log Analytics

## Prerequisites

- Azure subscription with OpenAI access in target region
- OpenAI quota for GPT-4o and text-embedding-3-large
- `terraform` ≥ 1.0 or `az` CLI ≥ 2.50

## Deployment — Terraform

```bash
cd ai-ml/azure-ai-foundry-rag/terraform

cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars

terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Deployment — Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-airag-dev --location eastus

az deployment group create \
  --resource-group rg-airag-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json \
  --parameters projectName=airag environment=dev
```

## Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `project_name` | — | Project name ≤ 12 lowercase alphanumeric |
| `environment` | `dev` | `dev` \| `staging` \| `prod` |
| `ai_search_sku` | `standard` | AI Search tier (standard for vector + semantic) |
| `semantic_search_sku` | `free` | `free` (limited) or `standard` (production) |
| `openai_deployments` | gpt-4o + ada-002 | Model deployment list |
| `deploy_function_app` | `true` | Deploy RAG orchestrator Azure Function |

## AI Search Index Design

After deployment, create the search index schema:

```json
{
  "name": "documents-index",
  "fields": [
    { "name": "id", "type": "Edm.String", "key": true },
    { "name": "content", "type": "Edm.String", "searchable": true },
    { "name": "title", "type": "Edm.String", "searchable": true, "filterable": true },
    { "name": "source", "type": "Edm.String", "filterable": true },
    {
      "name": "contentVector",
      "type": "Collection(Edm.Single)",
      "dimensions": 3072,
      "vectorSearchProfile": "hnsw-profile"
    }
  ],
  "vectorSearch": {
    "profiles": [{ "name": "hnsw-profile", "algorithm": "hnsw-config" }],
    "algorithms": [{ "name": "hnsw-config", "kind": "hnsw" }]
  },
  "semantic": {
    "configurations": [{
      "name": "semantic-config",
      "prioritizedFields": {
        "contentFields": [{ "fieldName": "content" }],
        "titleField": { "fieldName": "title" }
      }
    }]
  }
}
```

## Cost Estimate (dev tier)

| Resource | Approximate Monthly Cost |
|----------|--------------------------|
| Azure OpenAI (S0) | Pay-per-token |
| AI Search (standard) | ~$250 |
| Storage (LRS) | ~$5 |
| Key Vault | ~$5 |
| Azure Functions (Consumption) | ~$0–5 |
| Log Analytics | ~$10 |
| **Total** | **~$270 + token usage** |

## References

- [RAG solution design guide](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/rag/rag-solution-design-and-evaluation-guide)
- [Azure AI Search vector search](https://learn.microsoft.com/en-us/azure/search/vector-search-overview)
- [Azure OpenAI on your data](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/use-your-data)
- [Semantic ranking](https://learn.microsoft.com/en-us/azure/search/semantic-search-overview)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/azure-ai-foundry-rag/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account), [avm/res/search/search-service 0.13.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/search/search-service/0.13.1/avm/res/search/search-service).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0), [avm-res-search-searchservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-search-searchservice/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` and `Transaction` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.06 | $245.28 | $2,943.36 |
| Including example usage | $8.64 | $262.71 | $3,152.53 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
