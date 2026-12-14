# Azure AI Content Safety — Responsible AI Moderation Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview
Azure AI Content Safety provides text and image moderation APIs to detect harmful content (hate speech, violence, sexual content, self-harm). This pattern deploys Content Safety with private endpoint isolation, paired with Azure OpenAI for a complete moderation pipeline.

## Architecture

```
Application
  │ HTTPS (private endpoint only)
  ▼
┌──────────────────────────────────────────────────────────────────┐
│  Virtual Network (10.0.0.0/16)                                   │
│  Subnet: snet-pe (10.0.1.0/24)                                   │
│                                                                  │
│  ┌──────────────────────────┐  ┌─────────────────────────────┐  │
│  │  AI Content Safety       │  │  Azure OpenAI (gpt-4o)      │  │
│  │  (ContentSafety, S0)     │  │  Deployment: gpt-4o         │  │
│  │  Public access: Disabled │  │  10 capacity units          │  │
│  │  Private Endpoint        │  │  Private access only        │  │
│  └──────────────────────────┘  └─────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘

Log Analytics Workspace
(Content Safety diagnostic logs)
```

## Components

| Resource | Purpose |
|---|---|
| AI Content Safety (S0) | Text/image moderation API |
| Azure OpenAI (gpt-4o) | LLM for enriched moderation decisions |
| VNet + Private Endpoint | Network isolation for content safety |
| Log Analytics Workspace | API request and diagnostic logs |

## Moderation Categories
- **Hate** (0–7 severity levels)
- **Violence** (0–7 severity levels)
- **Sexual** (0–7 severity levels)
- **Self-harm** (0–7 severity levels)

## CAF Naming
- Content Safety: `cogs-acs-safe-<env>`
- OpenAI: `oai-acs-safe-<env>`
- VNet: `vnet-acs-safe-<env>`
- Private Endpoint: `pe-acs-safe-<env>-cs`
- Log Analytics: `law-acs-safe-<env>`

## Deployment

### Terraform
```bash
cd ai-ml/ai-content-safety/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep

Run this example from the starter folder containing this README.
```bash
az deployment group create \
  --resource-group rg-acs-safe-prod \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | ai-content-safety |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-AI-002 |
| DataClassification | Confidential |

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/ai-content-safety/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

The Cognitive Services module generates a custom subdomain for accounts where the original omitted one. Review the resulting endpoint when adopting an existing account.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.24 | $7.30 | $87.60 |
| Including example usage | $0.88 | $26.62 | $319.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
