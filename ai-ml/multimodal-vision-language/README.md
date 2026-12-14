# Multimodal AI with Azure OpenAI, Vision and Speech

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

This starter provisions an Azure OpenAI vision deployment, Azure AI Vision for image analysis and OCR, Azure AI Speech for transcription, and an API Management gateway. The Python example calls the OpenAI endpoint directly. The architecture notes show how to connect the services through gateway policies. [Architecture notes](ARCHITECTURE.md)

## Suggested model replacement

**GPT‑5.1 (`gpt-5.1`, version `2025-11-13`) is the suggested replacement for GPT‑4o and the default for new installations.** It accepts text and image inputs and is listed for regional Standard deployments in East US, the starter’s default region. Microsoft schedules its retirement for **July 13, 2027**. The remaining applicable public Azure offerings of the previous `gpt-4o` version `2024-11-20` retire **April 14, 2027**. Check your subscription’s quota before deploying. [Model capabilities](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure#gpt-51) · [Regional availability](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard#standardregional) · [Retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule#azure-openai)

| Setting | Terraform | Bicep | Default |
| --- | --- | --- | --- |
| Model ID | `model_name` | `modelName` | `gpt-5.1` |
| Model version | `model_version` | `modelVersion` | `2025-11-13` |
| Deployment name used by clients | `deployment_name` | `deploymentName` | `gpt-4o` (the original client alias) |

For a new installation, you can choose a name such as `vision-chat` and keep using it across model upgrades. Read the configured name from the Terraform output `openai_deployment_name` or the Bicep output `openAiDeploymentName`.

### Existing deployments

To keep the original deployment while evaluating GPT‑5.1, set the previous model and version **before** your first plan or deployment with these templates. Keep the existing deployment name.

| Implementation | Inputs to keep GPT‑4o |
| --- | --- |
| Terraform (`terraform.tfvars`) | `model_name = "gpt-4o"` and `model_version = "2024-11-20"` on separate lines |
| Bicep (Azure CLI) | `--parameters modelName=gpt-4o modelVersion=2024-11-20` |

Changing the model ID or deployment name forces Terraform to replace the Azure deployment. For a side-by-side trial, provision a second, separately managed deployment with its own name. Compare image descriptions and OCR results on representative inputs, then check latency and token cost before switching callers. Review the Terraform plan or Bicep what-if before applying. [Provider behavior](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/internal/services/cognitive/cognitive_deployment_resource.go) · [Quarterly model review](../MODEL_INVENTORY.md#quarterly-review)

## Source Reference

- [Vision-enabled chat models](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/gpt-with-vision)
- [Azure AI Vision overview](https://learn.microsoft.com/en-us/azure/ai-services/computer-vision/overview)
- [Azure AI Speech overview](https://learn.microsoft.com/en-us/azure/ai-services/speech-service/overview)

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
Vision model    (image analysis,   (speech-to-text,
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
| `azurerm_cognitive_account` (OpenAI) | Hosts the regional model endpoint |
| `azurerm_cognitive_deployment` | Selected vision model, version and client alias |
| `azurerm_cognitive_account` (Computer Vision) | Image analysis, OCR, spatial analysis |
| `azurerm_cognitive_account` (Speech) | Speech-to-text, text-to-speech |
| `azurerm_api_management` | Unified AI gateway, key rotation, rate limiting |
| `azurerm_monitor_diagnostic_setting` (×2) | OpenAI audit + APIM gateway logs |

## Prerequisites

- Azure subscription with OpenAI access (request at [aka.ms/oai/access](https://aka.ms/oai/access))
- Regional Standard capacity for the chosen model and version in `openai_location` or `openAiLocation`
- Terraform or Azure CLI with Bicep. The local tests use Terraform 1.13.5 and Bicep CLI 0.49.2.

## Usage

### Terraform

For a new installation, this example uses the client deployment name `vision-chat`. For an existing installation, keep your current name and follow the [migration guidance](#existing-deployments).

```bash
cd ai-ml/multimodal-vision-language/terraform
terraform init
terraform plan -out=vision.tfplan \
  -var project_name=multimodal \
  -var environment=dev \
  -var openai_location=eastus \
  -var deployment_name=vision-chat
```

After reviewing the plan, run `terraform apply vision.tfplan` to deploy it.

### Bicep

From the repository root, preview a new deployment in an existing resource group. Replace `$RESOURCE_GROUP` with its name. To deploy the reviewed parameters, use `az deployment group create` with the same arguments.

```bash
az deployment group what-if --resource-group "$RESOURCE_GROUP" \
  --template-file ai-ml/multimodal-vision-language/bicep/main.bicep \
  --parameters projectName=multimodal deploymentName=vision-chat
```

### Call the deployment with an image (Python)

Install the `openai` package and supply your endpoint, API key and deployment alias through the environment. For the Terraform example above, set `AZURE_OPENAI_ENDPOINT` from `terraform output -raw openai_endpoint` and `AZURE_OPENAI_DEPLOYMENT_NAME` from `terraform output -raw openai_deployment_name`. An existing client using the original alias can continue sending `gpt-4o` even when the underlying model changes. [Azure OpenAI v1 API](https://learn.microsoft.com/en-us/azure/foundry/openai/api-version-lifecycle)

```python
import base64
import os

from openai import OpenAI

client = OpenAI(
    base_url=os.environ["AZURE_OPENAI_ENDPOINT"].rstrip("/") + "/openai/v1/",
    api_key=os.environ["AZURE_OPENAI_API_KEY"],
)

with open("image.jpg", "rb") as f:
    image_b64 = base64.b64encode(f.read()).decode()

response = client.chat.completions.create(
    model=os.environ["AZURE_OPENAI_DEPLOYMENT_NAME"],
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
| `openai_location` | `eastus` | Regional Standard location for the selected model |
| `gpt4o_capacity_tpm` | `10` | Regional Standard capacity units for the selected model |
| `apim_sku` | `Developer` | Use `Standard` for production |

## Use Cases

| Scenario | Services used |
|---|---|
| Invoice / receipt extraction | Vision-enabled chat + AI Vision OCR |
| Product image classification | Vision-enabled chat + Computer Vision |
| Meeting transcript + summary | Speech transcription followed by model summarisation |
| Accessibility alt-text generation | Vision-enabled chat |
| Document QA with images | Send page images with the question |
| Safety content moderation | Vision-enabled chat + Azure Content Safety |

## Security Considerations

- For clients using APIM, configure backend authentication, subscription access and rate-limiting policies. The Python example calls the Azure OpenAI endpoint directly.
- Review the OpenAI audit logs and gateway diagnostic settings before handling production prompts or images.
- Set `networkAcls.defaultAction = "Deny"` and add APIM subnet to `virtualNetworkRules` for production.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.58 | $48.03 | $576.41 |
| Including example usage | $2.07 | $63.10 | $757.18 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


| Service | Pricing model |
|---|---|
| Azure OpenAI | Input and output tokens at the selected model’s regional rate, including image input tokens. [Azure pricing calculator](https://azure.microsoft.com/en-us/pricing/calculator/) |
| Computer Vision S1 | Transactions for each image analysis operation |
| Speech | Audio processed by the selected speech feature |
| API Management | Gateway tier, capacity and time provisioned |

## Next Steps

1. Add `azurerm_cognitive_account` for Azure Content Safety to moderate multi-modal inputs.
2. Switch APIM SKU to `Standard` for production SLA.
3. Enable private endpoints on all cognitive services for network isolation.
4. Integrate Azure AI Document Intelligence for structured document extraction.

## Local model-selection tests

From either Terraform implementation directory, run `terraform init -backend=false`, `terraform validate` and `terraform test`. Each suite checks the suggested model with the original client alias, the explicit GPT-4o pin for an existing deployment, and a custom alias.

From the repository root, run `python ai-ml/multimodal-vision-language/bicep/tests/validate.py` with Bicep CLI on PATH. It compiles both Bicep implementations and checks those three selections in each evaluated ARM template. These checks exercise the infrastructure configuration locally. Image quality, latency and subscription capacity require a live evaluation.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/multimodal-vision-language/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform with Azure Verified Modules

The [AVM Terraform implementation](AVM_Terraform/main.tf) uses the [Cognitive Services account module 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

The Cognitive Services module generates a custom subdomain for accounts where the original omitted one. Review the resulting endpoint when adopting an existing account.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
