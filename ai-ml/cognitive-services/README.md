# Azure Cognitive Services Multi-Service

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Cognitive Services multi-service account (kind: `CognitiveServices`) providing access to all Azure AI services — Vision, Language, Speech, Decision, and OpenAI — via a single endpoint and subscription key. Includes system-assigned identity, custom subdomain, and diagnostic settings.

## Source

[Azure AI services overview](https://learn.microsoft.com/en-us/azure/ai-services/what-are-ai-services)

## Category

`ai-ml`

## Status

`implemented`

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-cogsvcs-dev                                 │
│                                                                 │
│  Cognitive Services: cog-cogsvcs-dev (S0, Multi-Service)       │
│   ├─ Endpoint: https://cog-cogsvcs-dev.cognitiveservices.azure.com │
│   ├─ Identity: SystemAssigned                                   │
│   └─ APIs available:                                            │
│       ├─ Vision (Computer Vision, Custom Vision, Face)         │
│       ├─ Language (Text Analytics, Translator, LUIS)           │
│       ├─ Speech (Speech-to-Text, Text-to-Speech)               │
│       └─ Decision (Content Moderator, Anomaly Detector)        │
└────────────────────────────────────────────────────────────────┘
```

## Included AI Services (multi-service)

| Category | Services |
|---|---|
| Vision | Computer Vision, Custom Vision, Face, Form Recognizer |
| Language | Text Analytics, Translator, LUIS, QnA Maker |
| Speech | Speech-to-Text, Text-to-Speech, Speaker Recognition |
| Decision | Content Moderator, Anomaly Detector, Personalizer |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Account name must be globally unique (used as custom subdomain)
- Responsible AI terms must be accepted for some services (Face, Custom Vision)

## Usage

### Terraform

```bash
cd ai-ml/cognitive-services/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- F0: Free tier (limited calls/minute, dev/test only)
- S0: Pay-per-use; pricing varies by service and call volume
- See [Azure AI pricing](https://azure.microsoft.com/en-us/pricing/details/cognitive-services/)

## Security Considerations

- Use RBAC (`Cognitive Services User`) instead of subscription keys for production apps
- System-assigned identity enables server-to-service calls without stored credentials
- Enable Private Endpoint and disable public access for network isolation in production
- Audit logs record all API calls for compliance

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/cognitive-services/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
