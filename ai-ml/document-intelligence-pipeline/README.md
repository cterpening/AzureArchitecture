# Document intelligence ingestion infrastructure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The Terraform and Bicep starters provision separate private `documents` and `results` blob containers, Document Intelligence, Azure OpenAI, Azure AI Search, and a purge-protected Key Vault. The search and Document Intelligence service identities receive Storage Blob Data Reader on the storage account. Optional diagnostics export logs and metrics from Search, Document Intelligence and OpenAI to Log Analytics. For the baseline, an ingestion workload must still call the services, persist its results and populate the search index. It needs its own authentication and data-plane permissions.

The [optional emailed-PDF workflow](PDF_MAIL.md) supplies Outlook intake, per-page Document Intelligence processing and a Cosmos DB index.

## Terraform

Terraform creates a resource group and a regional model deployment. Select an Azure subscription that can create those resources and grant roles at the storage account and vault. Terraform grants the deploying principal Key Vault Secrets Officer. From this directory, preview the plan using Terraform 1.3 or later and AzureRM 5.16.0 as declared in [main.tf](terraform/main.tf).

```sh
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -var="location=eastus2" -var="openai_location=eastus"
```

## Bicep

Run from the starter directory against an existing resource group. Workload resources default to East US 2 and the OpenAI account defaults to East US. Set `location` and `openaiLocation` to approved deployment regions. The default provisions billable service infrastructure. To include a model deployment, supply `deployModel=true` after confirming subscription eligibility, the selected region, quota and capacity. The compatibility settings are regional Standard, `gpt-4o` version `2024-11-20` and capacity 30. The Terraform entry provisions this model by default. [Model history and migration guidance](MODEL_HISTORY.md)

```sh
bicep build bicep/main.bicep
python bicep/tests/validate.py --bicep bicep
az deployment group what-if --resource-group <resource-group> --template-file bicep/main.bicep
```

The deployment principal needs permission to assign roles at storage scope. Set `vaultOfficerObjectId` and `vaultOfficerType` only to grant a specific operator the Key Vault Secrets Officer role. Bicep uses deterministic names based on the resource group, project and environment. An existing Terraform-managed deployment has its own resource names and state. Review the preview before using another deployment tool in the same environment.

Local snapshot tests cover service placement, private containers, both identity grants, diagnostic destinations, model opt-in and monitoring opt-out. Data ingestion, document analysis and live model inference require a deployed workload and a representative document.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0), [avm-res-search-searchservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-search-searchservice/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/document-intelligence-pipeline/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus, eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.06 | $245.28 | $2,943.36 |
| Including example usage | $8.71 | $264.84 | $3,178.13 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
