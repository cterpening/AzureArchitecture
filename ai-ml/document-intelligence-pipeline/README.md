# Document intelligence ingestion infrastructure

The Terraform and Bicep starters provision separate private `documents` and `results` blob containers, Document Intelligence, Azure OpenAI, Azure AI Search, and a purge-protected Key Vault. The search and Document Intelligence service identities receive Storage Blob Data Reader on the storage account. Optional diagnostics export logs and metrics from Search, Document Intelligence and OpenAI to Log Analytics. For the baseline, an ingestion workload must still call the services, persist its results and populate the search index. It needs its own authentication and data-plane permissions.

The [optional emailed-PDF workflow](PDF_MAIL.md) supplies Outlook intake, per-page Document Intelligence processing and a Cosmos DB index.

## Terraform

Terraform creates a resource group and a regional model deployment. Select an Azure subscription that can create those resources and grant roles at the storage account and vault. Terraform grants the deploying principal Key Vault Secrets Officer. From this directory, preview the plan using Terraform 1.3 or later and the AzureRM 3.x provider declared in [main.tf](main.tf).

```sh
terraform init
terraform validate
terraform plan -var="location=eastus2" -var="openai_location=eastus"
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
