# Pattern #107 — Azure OpenAI Assistants API

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

> The [Assistants API sunset was August 26, 2026](https://learn.microsoft.com/en-us/azure/foundry/how-to/navigate-from-classic). Treat this as a historical infrastructure example. Review the migration to Foundry Agents and reprice the replacement workload before deployment.

Deploys an **Azure OpenAI** account with GPT-4o and text-embedding-3-large model deployments, a storage account for file/vector stores used by the Assistants API, and comprehensive diagnostic logging. The OpenAI managed identity receives blob contributor access for file operations.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Container for all resources |
| Log Analytics Workspace | `law-<project>-<suffix>` | Audit and trace log sink |
| Azure OpenAI Account | `oai-<project>-<suffix>` | OpenAI service endpoint |
| Deployment: GPT-4o | `gpt-4o` | Chat & assistants model |
| Deployment: Embedding | `text-embedding-3-large` | Vector embedding model |
| Storage Account | `st<project><suffix>` | Assistant file/vector store |
| Storage Container | `assistant-files` | Blob container for uploads |
| Role Assignment | Storage Blob Data Contributor | OpenAI MSI → storage |
| Diagnostic Setting | `diag-oai-<suffix>` | Audit + trace to Log Analytics |

## Prerequisites

- Azure subscription with `Microsoft.CognitiveServices` provider registered
- GPT-4o model quota available in the target region (check `az cognitiveservices usage list`)
- The deploying identity needs **Cognitive Services Contributor** on the subscription

## Usage

### Terraform

```hcl
module "openai_assistants" {
  source       = "./ai-ml/openai-assistants/terraform"
  project_name = "myproject"
  environment  = "dev"
  location     = "eastus"
  owner        = "ai-team"
  cost_center  = "CC-4001"
}
```

### Bicep

```bash
az deployment group create \
  --resource-group rg-myproject \
  --template-file bicep/main.bicep \
  --parameters projectName=myproject environment=dev \
               owner=ai-team costCenter=CC-4001
```

## Inputs

| Variable | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name, max 14 chars |
| `environment` | string | — | Environment label |
| `location` | string | `eastus` | Azure region |
| `log_retention_days` | number | `30` | Log retention in days |

## Outputs

| Output | Description |
|---|---|
| `openai_endpoint` | HTTPS endpoint for API calls |
| `gpt4o_deployment_name` | Deployment name for chat completions |
| `embedding_deployment_name` | Deployment name for embeddings |
| `storage_account_name` | Storage for assistant file uploads |
| `log_analytics_workspace_id` | Workspace resource ID |

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/openai-assistants/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.65 | $19.68 | $236.12 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
