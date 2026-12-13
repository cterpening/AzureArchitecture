# LLM Fine-Tuning on Azure AI Foundry

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — Fine-tune a foundation model](https://learn.microsoft.com/en-us/azure/ai-studio/concepts/fine-tuning-overview)
> **Category**: AI & Machine Learning
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

Provisions the infrastructure for **LLM fine-tuning on Azure AI Foundry**: an AI Foundry Hub workspace, Azure OpenAI (for base model access), ADLS Gen2 training data storage, ACR for model artifacts, Key Vault, and Application Insights. Fine-tuning jobs are submitted via the AI Foundry portal or SDK after infrastructure deployment.

## Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│ Resource Group                                                   │
│                                                                  │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  Azure AI Foundry Hub (MachineLearningServices/Hub kind)   │  │
│  │                                                            │  │
│  │  Fine-Tuning Job Flow:                                     │  │
│  │  1. Upload training data (JSONL) to ADLS                   │  │
│  │  2. Configure fine-tuning job in AI Foundry portal         │  │
│  │  3. Select base model (gpt-4o-mini, Phi-3, Llama, etc.)   │  │
│  │  4. Set hyperparameters (epochs, LR, batch size)           │  │
│  │  5. Submit — Hub provisions GPU compute automatically      │  │
│  │  6. Evaluate fine-tuned model metrics                      │  │
│  │  7. Deploy to managed online endpoint                      │  │
│  └────────────────────────┬───────────────────────────────────┘  │
│                           │                                      │
│  ┌────────────────────────▼───────────────────────────────────┐  │
│  │  Azure OpenAI (S0) — base model provider                   │  │
│  │  Supported fine-tuning models:                             │  │
│  │  • gpt-4o-mini (2024-07-18)                                │  │
│  │  • gpt-35-turbo (0125)                                     │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│  ADLS Gen2 (training data + checkpoints)                         │
│  ACR (fine-tuned model images)                                   │
│  Key Vault · App Insights · Log Analytics                        │
└──────────────────────────────────────────────────────────────────┘
```

## Supported Fine-Tuning Models (as of 2025)

| Model | Type | Notes |
|-------|------|-------|
| `gpt-4o-mini` | Azure OpenAI | Recommended for cost-effective fine-tuning |
| `gpt-35-turbo` | Azure OpenAI | Stable for instruction following |
| `Phi-3-mini` | AI Foundry Catalog | SLM, very cost-efficient |
| `Llama-3.1-8B` | AI Foundry Catalog | Open weights |

> **Region note**: Fine-tuning is only available in specific regions (Sweden Central, Switzerland West, eastus). Verify availability before deploying.

## CAF Compliance

| Check | Status |
|-------|--------|
| CAF naming (`aihub-`, `oai-`, `st`, `acr`, `kv-`, `log-`, `appi-`) | ✅ |
| 6 mandatory tags | ✅ |
| SystemAssigned managed identity | ✅ |
| RBAC on Key Vault | ✅ |
| Diagnostic settings → Log Analytics | ✅ |

## Deployment

```bash
cd ai-ml/ai-foundry-llm-fine-tuning/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform plan -out=tfplan && terraform apply tfplan
```

## Training Data Format (JSONL)

```jsonl
{"messages": [{"role": "system", "content": "You are a helpful assistant."}, {"role": "user", "content": "What is Azure?"}, {"role": "assistant", "content": "Azure is Microsoft's cloud platform..."}]}
```

Minimum: 10 examples. Recommended: 50–1000 examples for meaningful improvement.

## References

- [AI Foundry fine-tuning overview](https://learn.microsoft.com/en-us/azure/ai-studio/concepts/fine-tuning-overview)
- [Fine-tune gpt-4o-mini](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/fine-tuning)
- [AI Foundry Hub architecture](https://learn.microsoft.com/en-us/azure/ai-studio/concepts/ai-resources)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0), [avm-res-machinelearningservices-workspace 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-machinelearningservices-workspace/azurerm/0.10.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/ai-foundry-llm-fine-tuning/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.17 | $5.07 | $60.81 |
| Including example usage | $0.62 | $18.90 | $226.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
