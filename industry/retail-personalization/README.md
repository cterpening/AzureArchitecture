# Pattern #98 — Retail Personalization Engine

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Deploys an **AI-powered retail personalization engine** combining Azure OpenAI (GPT-4o), Azure AI Search, and Cosmos DB. This architecture enables real-time product recommendations, personalized search results, and user preference storage for e-commerce and retail workloads.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Logical container |
| Log Analytics Workspace | `log-<project>-<suffix>` | Centralised monitoring |
| Azure OpenAI | `oai-<project>-<suffix>` | GPT-4o model endpoint |
| OpenAI Deployment | `gpt-4o` | GPT-4o 2024-11-20 standard deployment |
| Azure AI Search | `srch-<project>-<suffix>` | Vector & semantic search |
| Cosmos DB Account | `cosmos-<project>-<suffix>` | User preference store |
| Cosmos DB Database | `recommendations` | SQL API database |
| Cosmos DB Container | `user-preferences` | Partitioned by `/userId` |
| Diagnostic Setting | `diag-cosmos-<suffix>` | Log/metric forwarding |

## Prerequisites

- Azure subscription with Contributor access
- OpenAI service quota approved for `gpt-4o` in your target region
- Resource providers `Microsoft.CognitiveServices`, `Microsoft.Search`, `Microsoft.DocumentDB` registered
- Terraform >= 1.3 or Azure CLI / Bicep toolchain

## Usage — Terraform

Native Terraform pins AzureRM 5.16.0. The `gpt-4o` deployment uses one unit of Standard capacity for model version `2024-11-20`. The Cosmos container uses the single hash partition path `/userId` with 400 RU/s. For an existing deployment, set `ARM_SUBSCRIPTION_ID`, initialize with `terraform init -upgrade` and inspect a state-backed plan for model, capacity or container replacement before applying. [Provider upgrade and adoption](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

```hcl
module "retail_personalization" {
  source       = "./industry/retail-personalization/terraform"
  project_name = "retailapp"
  environment  = "prod"
  location     = "eastus"
  owner        = "ecommerce-team"
  cost_center  = "CC-3001"
}
```

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=retailapp" -var="owner=ecommerce-team" -var="cost_center=CC-3001"
terraform -chdir=terraform apply
```

## Usage — Bicep

```bash
az group create --name rg-retailapp-prod --location eastus
az deployment group create \
  --resource-group rg-retailapp-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=retailapp owner=ecommerce-team costCenter=CC-3001
```

## Variables

| Name | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name (max 14, lowercase alphanumeric) |
| `environment` | string | `dev` | Environment (dev/staging/prod) |
| `location` | string | `eastus` | Azure region |
| `log_retention_days` | number | `30` | Log Analytics retention (days) |
| `owner` | string | — | Owner tag value |
| `cost_center` | string | — | Cost centre tag value |
| `tags` | map(string) | `{}` | Additional tags |

## Outputs

| Name | Description |
|---|---|
| `resource_group_name` | Resource group name |
| `openai_endpoint` | Azure OpenAI endpoint URL |
| `search_service_name` | AI Search service name |
| `cosmosdb_endpoint` | Cosmos DB endpoint URL |
| `log_analytics_workspace_id` | Log Analytics workspace resource ID |

## Region Considerations

GPT-4o model availability varies by region. Supported regions include: East US, East US 2, Sweden Central, West Europe. Verify quota availability before deploying to a non-default region.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.83 | $268.64 | $3,223.68 |
| Including example usage | $9.47 | $287.94 | $3,455.28 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Azure OpenAI (S0): Pay-per-token, no base charge — GPT-4o at ~$0.005/1K input tokens
- AI Search Standard: ~$250/month per replica/partition unit
- Cosmos DB (400 RU/s): ~$23/month for provisioned throughput
- Consider Serverless Cosmos DB for dev/low-traffic environments

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/retail-personalization/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account), [avm/res/search/search-service 0.13.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/search/search-service/0.13.1/avm/res/search/search-service).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-search-searchservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-search-searchservice/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
