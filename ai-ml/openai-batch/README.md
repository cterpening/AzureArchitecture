# Azure OpenAI Batch API

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure OpenAI Cognitive Services account (S0 SKU) with supporting Blob Storage containers for batch job input/output. Enables large-scale, asynchronous batch inference workloads at lower cost than online endpoints.

## Source
[Azure OpenAI Batch overview](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/batch)

## Category
ai-ml

## Status
✅ implemented

## Architecture Overview
An Azure OpenAI account is provisioned with a system-assigned managed identity. Two blob containers (`batch-input`, `batch-output`) provide staging areas for JSONL batch files. Diagnostic settings capture Audit and RequestResponse logs to Log Analytics.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_cognitive_account` | Azure OpenAI account (S0) |
| `azurerm_storage_account` | Batch I/O staging storage |
| `azurerm_storage_container` (×2) | batch-input, batch-output containers |
| `azurerm_log_analytics_workspace` | Centralised logging |
| `azurerm_monitor_diagnostic_setting` | OpenAI diagnostics |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Approved Azure OpenAI access in the target subscription

## Usage
```bash
cd ai-ml/openai-batch/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add model deployments via `azurerm_cognitive_deployment` after account creation
- Restrict public network access and add private endpoint for production
- Enable customer-managed keys on the storage account

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

The Cognitive Services module generates a custom subdomain for accounts where the original omitted one. Review the resulting endpoint when adopting an existing account.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/openai-batch/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
