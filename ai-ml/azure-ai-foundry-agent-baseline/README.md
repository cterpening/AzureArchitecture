# Azure AI Foundry Agent Service Baseline

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — AI Foundry Agent Service Baseline](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone)
> **Category**: AI & Machine Learning
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

This pattern deploys a production-ready **Azure AI Foundry Agent Service** baseline — an AI Hub backed by Azure OpenAI, Azure AI Search, managed identity, Key Vault, and Storage. It enables multi-agent orchestration workflows with grounded RAG retrieval, using only Microsoft-managed identities (no secrets in config).

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│ Resource Group: rg-<project>-<env>-<suffix>                         │
│                                                                     │
│  ┌─────────────────────┐       ┌──────────────────────────────┐    │
│  │  Azure AI Foundry   │       │     Azure OpenAI             │    │
│  │  Hub (AI Hub)       │──────▶│  • gpt-4o                    │    │
│  │                     │       │  • gpt-4o-mini               │    │
│  │  AI Project         │       │  • text-embedding-3-large    │    │
│  └──────────┬──────────┘       └──────────────────────────────┘    │
│             │                                                        │
│             │                  ┌──────────────────────────────┐    │
│             └─────────────────▶│     Azure AI Search          │    │
│                                │  (grounding / RAG index)     │    │
│                                └──────────────────────────────┘    │
│                                                                     │
│  ┌───────────────────┐  ┌─────────────────┐  ┌──────────────────┐ │
│  │  Key Vault        │  │ Storage Account │  │  App Insights    │ │
│  │  (secrets/certs)  │  │  (artifacts)    │  │  + Log Analytics │ │
│  └───────────────────┘  └─────────────────┘  └──────────────────┘ │
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │  User-Assigned Managed Identity — no secrets, RBAC only      │  │
│  └──────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
```

## Resources Deployed

| Resource | Type | Purpose |
|----------|------|---------|
| AI Hub | `azurerm_machine_learning_workspace` (Hub) | AI Foundry top-level hub |
| AI Project | `azurerm_machine_learning_workspace` (Project) | Agent workloads |
| Azure OpenAI | `azurerm_cognitive_account` (OpenAI) | LLM + embedding models |
| Azure AI Search | `azurerm_search_service` | Grounding / RAG retrieval |
| Key Vault | `azurerm_key_vault` | Secrets & certificates |
| Storage Account | `azurerm_storage_account` | Artifacts & datasets |
| App Insights | `azurerm_application_insights` | Telemetry |
| Log Analytics | `azurerm_log_analytics_workspace` | Centralized logs |
| User Identity | `azurerm_user_assigned_identity` | Secretless auth |
| Container Registry | `azurerm_container_registry` (optional) | Custom agent images |

## CAF Compliance

- **Naming**: All resources follow CAF naming conventions (`rg-`, `aihub-`, `oai-`, `srch-`, `kv-`, etc.)
- **Tagging**: 6 mandatory tags — `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- **Identity**: User-assigned managed identity — no stored credentials
- **RBAC**: Least-privilege role assignments (Cognitive Services OpenAI User, Search Index Data Contributor, etc.)
- **Key Vault**: Soft-delete + purge protection enabled, RBAC authorization
- **Monitoring**: Diagnostic settings → Log Analytics for all resources
- **TLS**: Storage enforces TLS 1.2 minimum

## Prerequisites

- Azure subscription with AI Foundry quotas in target region
- OpenAI model quota (GPT-4o, GPT-4o-mini, text-embedding-3-large)
- `az` CLI ≥ 2.50 and `terraform` ≥ 1.0

## Deployment — Terraform

```bash
cd ai-ml/azure-ai-foundry-agent-baseline/terraform

# Copy and edit variables
cp terraform.tfvars.example terraform.tfvars

# Initialize and deploy
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Deployment — Bicep

```bash
# Create resource group
az group create --name rg-aiagent-dev --location eastus

# Deploy
az deployment group create \
  --resource-group rg-aiagent-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json \
  --parameters projectName=aiagent environment=dev
```

## Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `project_name` | — | Project name (lowercase alphanumeric ≤ 12 chars) |
| `environment` | `dev` | `dev` \| `staging` \| `prod` |
| `location` | `eastus` | Azure region (must support AI Foundry) |
| `openai_sku` | `S0` | Azure OpenAI pricing tier |
| `ai_search_sku` | `basic` | AI Search tier |
| `enable_acr` | `false` | Deploy Container Registry for custom images |
| `log_retention_days` | `30` | Log Analytics retention (30–730) |
| `openai_deployments` | gpt-4o, gpt-4o-mini, embedding | Model deployments list |

## Model Deployments (default)

| Deployment | Model | Version | TPM Capacity |
|------------|-------|---------|-------------|
| `gpt-4o` | GPT-4o | 2024-11-20 | 10K |
| `gpt-4o-mini` | GPT-4o-mini (eligible existing deployments only) | 2024-07-18 | 20K |
| `text-embedding-3-large` | Embedding 3 Large | 1 | 30K |

## Security Considerations

- All inter-service authentication uses managed identity — no connection strings
- Key Vault purge protection prevents accidental permanent deletion
- Storage denies public blob access
- OpenAI diagnostic logs capture all API requests for audit
- RBAC-only Key Vault (no legacy access policies)

## Cost Estimate (dev tier)

| Resource | Approximate Monthly Cost |
|----------|--------------------------|
| Azure OpenAI (S0) | Pay-per-token |
| AI Search (basic) | ~$75 |
| Storage (LRS) | ~$5 |
| Key Vault (standard) | ~$5 |
| Log Analytics (30-day) | ~$10 |
| App Insights | ~$5 |
| **Total** | **~$100 + token usage** |

## References

- [Azure AI Foundry documentation](https://learn.microsoft.com/en-us/azure/ai-foundry/)
- [Azure OpenAI Service](https://learn.microsoft.com/en-us/azure/ai-services/openai/)
- [Azure AI Search](https://learn.microsoft.com/en-us/azure/search/)
- [CAF AI/ML workloads](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/ai-machine-learning-resource-organization)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-machinelearningservices-workspace 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-machinelearningservices-workspace/azurerm/0.10.0), [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0), [avm-res-search-searchservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-search-searchservice/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/azure-ai-foundry-agent-baseline/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Office supply approval workflow

Two agents prepare and review a request before a separate approver releases it to a private stockroom. [Deploy and exercise the workflow](stock-requests/README.md)

## Dynamic agent pool

The private AKS factory routes a request by capability and sample utterances, falls back to a second specialist during an outage, and keeps conversation history per caller. [Deploy and exercise the agent pool](agent-pool/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $2.42 | $73.73 | $884.76 |
| Including example usage | $3.01 | $91.49 | $1,097.89 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
