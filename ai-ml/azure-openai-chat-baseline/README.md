# Azure OpenAI chat baseline

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

This starter hosts a Python chat application on App Service. For each message the sample queries Azure AI Search, adds retrieved text and conversation history to the prompt, calls Azure OpenAI and stores the exchange in Cosmos DB. The sample returns the titles and links of retrieved documents with its answer. The original Architecture Center article now redirects to the Microsoft Foundry chat baseline. The repository implements an Azure OpenAI variant. [Original article](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-openai-e2e-chat) · [Current Foundry architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-microsoft-foundry-chat)

**Category** `ai-ml`. Chat and Word export have passed local application and infrastructure tests. Live model quality, private networking and deployment permissions require a target environment.

## Choose an infrastructure entry point

| Entry point | What to configure |
| --- | --- |
| [Terraform](terraform/main.tf) | Set `project_name` and `environment`. The [example inputs](terraform/terraform.tfvars.example) show the East US default, regional model versions, Search capacity, App Service plan and monitoring. `enable_private_endpoints` defaults to false. Enabling it adds private endpoints, DNS and app VNet integration and closes public App Service ingress. Run Terraform from a network that can resolve and reach private Storage and Key Vault endpoints for data-plane operations. |
| [Bicep](bicep/README.md) | The original JSON sample creates its resource group. The [workload parameters](bicep/workload.bicepparam) set `deployWorkload = true` and enable private networking. Set the project, environment, region, model aliases and access options before a preview. |
| [Application](examples/README.md) | Package the Flask app separately, configure its endpoints and deployment alias, and populate the Search index before sending a grounded chat request. |

The app uses Microsoft Entra credentials to call OpenAI, Search and Cosmos DB. Terraform also stores service keys in Key Vault for its key-based integration settings. Terraform enables both keys and role-based data access on Search. [Search authorization modes](https://learn.microsoft.com/en-us/azure/search/search-security-enable-roles)

The optional [grounded Word export](DOCUMENT_GENERATION.md) uses the existing Search index and chat deployment. An authorized caller can download a cited Word brief and replay it from a private output container.

## Model selection

The compatibility model is `gpt-4o` version `2024-11-20`. The local comparison uses `gpt-5.1` version `2025-11-13` in the same region and regional Standard deployment type. The app reads `AZURE_OPENAI_DEPLOYMENT_NAME` to route requests and `AZURE_OPENAI_MODEL_NAME` to select the supported request parameters. Terraform also declares `text-embedding-3-large` version `1`. The sample queries the Search index by text. Vector ingestion and retrieval require additional application configuration. [Regional model review and retirement dates](../MODEL_INVENTORY.md)

## Run the local checks

From this folder, using Terraform 1.13.5 and the example's installed Python dependencies:

```powershell
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python -m unittest discover -s examples/tests
```

The Terraform tests plan with mock providers. The Python tests use a loopback HTTP service to check the real SDK's request, prompt and returned citations. The [Bicep guide](bicep/README.md) lists its compiler and snapshot checks.

## Connect a deployed application

1. Deploy the Python package from `examples/` to the provisioned App Service. The sample uses `/health` for its process health check.
2. Create and populate the Search index named by `AZURE_SEARCH_INDEX_NAME` (default `documents`). The sample selects `id`, `title`, `content` and `url`. Grant the ingestion identity write access and the application identity read access.
3. Test retrieval with a known document, make a chat request and confirm the session and messages persist in Cosmos DB. Budget for the service plan, Search capacity, model usage and any selected private endpoints or monitoring.
4. Before exposing chat history to users, authenticate requests and derive the user ID from the verified identity. The demonstration accepts a browser-supplied user ID. In private mode, arrange network reachability for the app, deployment endpoint and data services.

The [architecture notes](ARCHITECTURE.md) discuss design extensions, including multi-region recovery, caching and vector retrieval. The [application guide](examples/README.md) describes the runnable endpoints.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-search-searchservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-search-searchservice/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/azure-openai-chat-baseline/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics`, `Requests`, and `Transaction` through `enabled_metric`. Key Vault explicitly uses access policies. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $11.78 | $358.43 | $4,301.16 |
| Including example usage | $12.37 | $376.36 | $4,516.33 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
