# Azure AI Search Semantic + Vector RAG

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Implements the [Azure AI Search Semantic + Vector RAG](https://learn.microsoft.com/en-us/azure/search/retrieval-augmented-generation-overview) pattern — Azure AI Search with semantic ranking and vector search capabilities, paired with Azure OpenAI embeddings (text-embedding-3-large) and GPT-4o completion for Retrieval-Augmented Generation (RAG).

The optional document-image workflow adds managed image extraction, projection and retrieval for PDF figures. It includes a reproducible source document and local integration tests. [Document image serving](image-serving/README.md)

The optional metadata workflow joins file content and author from Blob Storage with type and business impact from Table Storage. Readers can query both sources through one index. [File content and metadata](metadata/README.md)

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
- **Key Vault** — Terraform stores the OpenAI API key and Search admin key. Bicep provisions the vault.
- **RBAC** — Terraform grants the Search managed identity read access to the corpus. Bicep grants source read access for the enabled image and metadata workflows.
- **Log Analytics** — Search OperationLogs for query and indexing telemetry

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-ai-search-vector-rag-<env>` | Terraform creates the group. Bicep uses the group supplied by the operator. |
| AI Search Service | `srch-<project>-<env>-<suffix>` | Standard, semantic enabled |
| Azure OpenAI | `oai-<project>-<env>-<suffix>` | Embeddings + GPT-4o |
| Storage Account | `stcorpus<project><suffix>` | Documents container |
| Key Vault | `kv-<project>-<suffix>` | RBAC mode |
| Log Analytics | `log-ai-search-vector-rag-<env>` or `log-<project>-<env>-<suffix>` | Terraform and Bicep names respectively. PerGB2018. |

## Prerequisites

- Azure OpenAI access approved for the subscription
- Terraform 1.13.5 for the local mock tests or Bicep CLI 0.49.2 for snapshots. Azure CLI sign-in is required for cloud examples.

## Usage — Terraform

```bash
cd ai-ml/ai-search-vector-rag/terraform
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

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus, eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.06 | $245.28 | $2,943.36 |
| Including example usage | $8.71 | $264.99 | $3,179.84 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


Search capacity depends on service tier, replicas, partitions and semantic usage. The base model deployments are text-embedding-3-large and GPT-4o. Standard image extraction adds document analysis, model inference, Blob transactions and storage. Estimate the intended region and deployment size before using Azure. [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/)

## Known Gaps

- The baseline leaves the application index to the caller. The optional image workflow installs a Blob knowledge source that generates the data source, skillset, indexer and index. [Document image serving](image-serving/README.md)
- Private endpoint for Search and OpenAI not included

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/ai-search-vector-rag/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/search/search-service 0.13.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/search/search-service/0.13.1/avm/res/search/search-service), [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-search-searchservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-search-searchservice/azurerm/0.4.0), [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container and table in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
