# Multi-Modal AI — Vision + Language (GPT-4o Vision)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

End-to-end multi-modal AI pipeline combining **Azure OpenAI GPT-4o** (vision + language understanding), **Azure AI Vision** (image analysis, OCR, object detection), and **Azure AI Speech** (speech-to-text), unified behind an **API Management** gateway. Applications submit images, documents, or audio to a single API endpoint and receive rich natural-language responses grounded in visual and audio content.

## Source Reference

- [Azure OpenAI GPT-4o vision](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/models#gpt-4o-and-gpt-4-turbo)
- [Azure AI Vision overview](https://learn.microsoft.com/en-us/azure/ai-services/computer-vision/overview)
- [Azure AI Speech overview](https://learn.microsoft.com/en-us/azure/ai-services/speech-service/overview)
- [Multi-modal with Azure AI](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/gpt-with-vision)

## Category

`ai-ml`

## Status

✅ Implemented

## Architecture Overview

```
Client Application
        │
        ▼
  API Management Gateway (apim-*)
        │  routes by path:
  ┌─────┼──────────────────────────────┐
  ▼     ▼                              ▼
Azure OpenAI    Azure AI Vision    Azure AI Speech
GPT-4o          (image analysis,   (speech-to-text,
(vision+lang)   OCR, objects)      speaker ID)
  │                   │                  │
  └───────────────────┴──────────────────┘
                       │ results
                       ▼
               Storage Account
              (inputs/ + outputs/)
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Gateway logs, AI service metrics |
| `azurerm_key_vault` | Service key storage |
| `azurerm_storage_account` | Image/audio input staging + output storage |
| `azurerm_cognitive_account` (OpenAI, GPT-4o) | Multi-modal vision + language model |
| `azurerm_cognitive_deployment` (gpt-4o) | GPT-4o `2024-11-20` deployment |
| `azurerm_cognitive_account` (Computer Vision) | Image analysis, OCR, spatial analysis |
| `azurerm_cognitive_account` (Speech) | Speech-to-text, text-to-speech |
| `azurerm_api_management` | Unified AI gateway, key rotation, rate limiting |
| `azurerm_monitor_diagnostic_setting` (×2) | OpenAI audit + APIM gateway logs |

## Prerequisites

- Azure subscription with OpenAI access (request at [aka.ms/oai/access](https://aka.ms/oai/access))
- OpenAI available in `openai_location` region
- Terraform ≥ 1.0 / Azure CLI with Bicep

## Usage

### Terraform

```bash
cd ai-ml/multimodal-vision-language/terraform
terraform init
terraform apply \
  -var project_name=multimodal \
  -var environment=dev \
  -var openai_location=eastus
```

### Call GPT-4o with an image (Python)

```python
from openai import AzureOpenAI
import base64

client = AzureOpenAI(
    azure_endpoint="<openai-endpoint>",
    api_version="2024-10-21",
)

with open("image.jpg", "rb") as f:
    image_b64 = base64.b64encode(f.read()).decode()

response = client.chat.completions.create(
    model="gpt-4o",
    messages=[
        {
            "role": "user",
            "content": [
                {"type": "text", "text": "Describe what you see in this image."},
                {"type": "image_url", "image_url": {"url": f"data:image/jpeg;base64,{image_b64}"}}
            ]
        }
    ]
)
print(response.choices[0].message.content)
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `openai_location` | `eastus` | Region with GPT-4o availability |
| `gpt4o_capacity_tpm` | `10` | Tokens per minute (×1000) |
| `apim_sku` | `Developer` | Use `Standard` for production |

## Use Cases

| Scenario | Services used |
|---|---|
| Invoice / receipt extraction | GPT-4o vision + AI Vision OCR |
| Product image classification | GPT-4o vision + Computer Vision |
| Meeting transcript + summary | AI Speech (STT) → GPT-4o summarisation |
| Accessibility alt-text generation | GPT-4o vision |
| Document QA with images | GPT-4o vision (PDF page screenshots) |
| Safety content moderation | GPT-4o vision + Azure Content Safety |

## Security Considerations

- All AI service keys managed through APIM named values sourced from Key Vault (APIM MSI → Key Vault Secrets User).
- APIM enforces rate limiting and subscription keys — clients never hold AI service keys directly.
- Diagnostic logs capture all model invocations for audit.
- Set `networkAcls.defaultAction = "Deny"` and add APIM subnet to `virtualNetworkRules` for production.

## Cost Considerations

| Service | Pricing model |
|---|---|
| GPT-4o | ~$2.50/1M input tokens, ~$10/1M output tokens |
| Computer Vision S1 | ~$1.50/1,000 transactions |
| Speech | ~$1/hour of audio |
| APIM Developer | ~$0.07/hour (not for production SLA) |

## Next Steps

1. Add `azurerm_cognitive_account` for Azure Content Safety to moderate multi-modal inputs.
2. Switch APIM SKU to `Standard` for production SLA.
3. Enable private endpoints on all cognitive services for network isolation.
4. Integrate Azure AI Document Intelligence for structured document extraction.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/multimodal-vision-language/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

The Cognitive Services module generates a custom subdomain for accounts where the original omitted one. Review the resulting endpoint when adopting an existing account.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
