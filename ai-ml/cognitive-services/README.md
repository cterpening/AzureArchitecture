# Azure Cognitive Services Multi-Service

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
cd ai-ml/cognitive-services
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

## Cost Considerations

- F0: Free tier (limited calls/minute, dev/test only)
- S0: Pay-per-use; pricing varies by service and call volume
- See [Azure AI pricing](https://azure.microsoft.com/en-us/pricing/details/cognitive-services/)

## Security Considerations

- Use RBAC (`Cognitive Services User`) instead of subscription keys for production apps
- System-assigned identity enables server-to-service calls without stored credentials
- Enable Private Endpoint and disable public access for network isolation in production
- Audit logs record all API calls for compliance
