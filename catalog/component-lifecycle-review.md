# Starter component lifecycle review

The initial December 8, 2026 review covered 269 starter folders. The December 9 follow-ups below record the additional checks and fixes. The [starter validation log](../STARTER_REFRESH_LOG.md) records the local tests and migration notes. The [initial findings](https://github.com/cterpening/AzureArchitecture/blob/6b102537/catalog/component-lifecycle-review.md) preserve the original settings and Microsoft references for comparison.

## Hosting, runtimes and images

| Affected starter or group | Result |
| --- | --- |
| Serverless API, Functions Flex Consumption, Event-driven Architecture | The [Serverless API](../integration/serverless-api/README.md), [Flex starter](../compute/functions-flex-consumption/README.md) and both [event-driven workers](../integration/event-driven-architecture/README.md) use .NET 11 isolated on Linux Flex Consumption. Each Flex app has deployment storage and identity permissions. The event-driven starter publishes the Event Grid and Service Bus workers as separate packages. |
| Event Hubs performance | Uses the supported .NET 10 isolated Premium worker. Its settings and package build target the same runtime. Existing applications need a coordinated worker and package cutover. [Starter](../integration/event-hubs-functions-performance/README.md) · [Functions language and hosting matrix](https://learn.microsoft.com/en-us/azure/azure-functions/supported-languages) |
| Eight Node.js 18 starter defaults | App Service and Functions Premium use Node 24, while the Linux Consumption event handler uses 22. The managed Static Web Apps API sample also uses 22. The checks cover the Linux runtime for apps and slots. [Hosted runtime checks](../scripts/check-hosted-runtimes.py) |
| App Service .NET 7 and 8 | The Azure DevOps app and slot, deployment stamps and multi-region active-active now use .NET 10 LTS. Basic and Multi-region Web App also use .NET 10. Two historical split templates and a legacy parameter file retain their original .NET 8 text. [Microsoft .NET support policy](https://dotnet.microsoft.com/en-us/platform/support/policy) |
| Windows Logic Apps Standard | Both starters use the documented deployed workflow worker, `dotnet`. Their Windows Terraform host settings retain Microsoft's documented Node `~18` example. A local Standard host ran the same inline workflow on Node 18 and 22. Node 24 was rejected by the JavaScript worker. Check the candidate on a separate deployed app with representative workflows. [Runtime test matrix](../integration/logic-apps-standard/examples/inline-order/README.md) [Enterprise starter](../integration/logic-apps-enterprise/README.md) · [Standard starter](../integration/logic-apps-standard/README.md) |
| Synapse Spark | Both Terraform Spark pools use Spark 3.5 under AzureRM 4.58. The end-to-end Bicep pool also uses 3.5. The ETL Bicep code creates the workspace only. Test application libraries and notebooks before moving an existing pool. [ETL starter](../data/etl-data-factory-synapse/README.md) · [End-to-end starter](../data/synapse-analytics-end-to-end/README.md) |
| Ubuntu VM images | CycleCloud Slurm and Availability Zones select Ubuntu 24.04 Gen2. The Intel SGX DCsv3 starter selects its documented Ubuntu 22.04 Gen2 image. New scale-set images and VM replacements require workload validation. [CycleCloud](../hpc/cyclecloud-slurm/README.md) · [Availability Zones](../reliability/availability-zones/README.md) · [Confidential computing](../security/azure-confidential-computing/README.md) |
| Azure Virtual Desktop session hosts | Terraform and Bicep now select Windows 11 Enterprise multi-session 25H2. The starter documents draining and replacing hosts running 23H2. [Azure Virtual Desktop](../compute/azure-virtual-desktop/README.md) |

## Services with eligibility restrictions or retirement dates

| Service | What to use the starter for |
| --- | --- |
| Azure Orbital, MariaDB and HPC Cache | Historical configurations for retired services. [Orbital](../industry/azure-orbital/README.md) · [MariaDB](../database/mariadb/README.md) · [HPC Cache](../compute/azure-hpc-cache/README.md) |
| IoT Central | Existing eligible applications can run through September 20, 2029. New application creation ended September 23, 2026. The starter links to IoT Hub and Fabric transition guidance. [IoT Central](../industry/iot-central/README.md) |
| Classic CDN | New profiles and domains closed in August 2025. Classic addresses and configuration concern existing estates. Both starters now have tested Front Door Standard paths for fresh deployments or side-by-side cutovers. The blob website routes all paths. The Static Web Apps variant routes public media only. [Blob static site](../web/cdn-blob-static-site/README.md) · [Static Web Apps with CDN](../web/static-web-apps-cdn/README.md) · [Front Door starter](../web/azure-front-door-cdn/README.md) |
| Classic Azure Cache for Redis | Four starters use the classic resource. New-customer creation is restricted and retirement is September 30, 2028. The folder named `managed-redis` provisions a classic Premium cache. Its Bicep and Terraform now both select the supported Redis 6 engine. [Redis starter](../database/managed-redis/README.md) · [Microsoft eligibility and retirement guidance](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new) |
| Azure Spring Apps, Lab Services, Azure AD B2C | Spring Apps creation requires an eligible existing customer. Lab Services requires an eligible subscription and retires June 28, 2027. The B2C workload requires an eligible existing tenant. [Spring Apps](../compute/azure-spring-apps/README.md) · [Lab Services](../devops/lab-services/README.md) · [B2C](../security/entra-external-id-b2c/README.md) |
| Synapse Link for Cosmos DB, Cosmos DB for PostgreSQL, Dev Box | Both Synapse Link starters document existing-project use and the Fabric mirroring alternative. PostgreSQL elastic clusters are the current guidance for new projects. Dev Box eligibility is subscription-specific and retirement is September 18, 2028. [Synapse Link](../data/cosmos-db-synapse-link/README.md) · [Cosmos DB for PostgreSQL](../database/cosmos-db-postgresql/README.md) · [Dev Box](../devops/azure-dev-box/README.md) |
| Azure Maps and Blueprints | Both Maps entry points accept Gen2 only. Blueprints provides governance scaffolding and documents the phased retirement ending January 31, 2027. [Azure Maps](../industry/azure-maps/README.md) · [Blueprints](../governance/azure-blueprints/README.md) |

## Terraform CLI and providers

The baseline tests use Terraform 1.13.5. Terraform 1.17.3 repeated the six partial AKS tests against AzureRM 3.117.1. All six validated and the twelve targeted cases passed. The full mocks still returned empty Azure-generated nested properties. The [provider review](terraform-provider-review.md) records the second sweep against the current AzureRM, AzAPI, AzureAD and Random releases.

Azure Sandbox and Resource Graph pin AzureRM 5.16.0. Each starter documents the subscription registration settings and existing-state review. Entra group management now uses AzureAD 3.10.x with tests for the two security groups and the Reader grant. [Sandbox](../governance/azure-sandbox/README.md) · [Resource Graph](../governance/resource-graph/README.md) · [Entra groups](../security/pim-conditional-access/README.md)

## ARM schema changes

Azure Arc-enabled PostgreSQL retired in July 2025 and indirectly connected Arc SQL Managed Instance retired in September 2025. The Arc starter uses direct connectivity, the `2026-01-01` data controller API and the installed extension’s actual Kubernetes profile. [Arc starter](../hybrid/arc-data-services/README.md) · [PostgreSQL retirement](https://learn.microsoft.com/en-us/azure/azure-arc/data/what-is-azure-arc-enabled-postgresql) · [SQL connectivity](https://learn.microsoft.com/en-us/azure/azure-arc/data/connectivity)

Resource Graph shared queries use the published `2024-04-01` API in both languages. The Health Data Services workspace, FHIR and DICOM Bicep declarations use `2024-03-31`. Local regression tests check valid resource names, the FHIR audience, export destination and storage grant. [Shared queries](https://learn.microsoft.com/en-us/azure/templates/microsoft.resourcegraph/2024-04-01/queries) · [Health starter](../industry/healthcare-apis-fhir/README.md)

## Azure OpenAI model pins

Ten of the eleven starters in the December 8 GPT-4o review still default to `gpt-4o` version `2024-11-20`. The vision starter now defaults to the suggested replacement, `gpt-5.1` version `2025-11-13`, and accepts an explicit GPT-4o pin. The agent baseline also defaults to `gpt-4o-mini` version `2024-07-18`. The Terraform deployments use regional `Standard`. Availability depends on the model version, deployment SKU, subscription and region. [Vision starter](../ai-ml/multimodal-vision-language/README.md#suggested-model-replacement) · [Deployment availability by region and SKU](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard)

| Model version | Finding on 8 December 2026 |
| --- | --- |
| `gpt-4o` `2024-11-20` | Microsoft lists the version as **Legacy**. The retirement date for remaining active customer-facing base-model offerings in public Azure is 14 April 2027. The regional Standard matrix marks East US as available and West Europe as unavailable. Already-retired regional Standard offerings stay retired. [Retirement schedule, footnote 3](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule), [regional matrix](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard) |
| `gpt-4o-mini` `2024-07-18` | **Deprecated**. Only a subscription with a previous deployment of this model version is eligible for new deployments. Remaining active public Azure base-model offerings retire on 14 April 2027. Microsoft lists fine-tuning on a separate schedule. [Lifecycle stage definitions](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirements), [retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule) |
| `gpt-4o` `2024-05-13` | This older version appears in migration comments in the affected IaC. Its regional Standard offering retired on 31 March 2026. Remaining applicable offerings retire 14 January 2027. The March date applies to this model version and SKU. [Retirement schedule, footnote 2](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule) |

| Starter | Files containing a model-version setting |
| --- | --- |
| `ai-ml/ai-content-safety` | [ai-content-safety.tf](../ai-ml/ai-content-safety/terraform/ai-content-safety.tf), [bicep/main.bicep](../ai-ml/ai-content-safety/bicep/main.bicep) |
| `ai-ml/ai-search-vector-rag` | [ai-search-vector-rag.tf](../ai-ml/ai-search-vector-rag/terraform/ai-search-vector-rag.tf), [bicep/main.bicep](../ai-ml/ai-search-vector-rag/bicep/main.bicep) |
| `ai-ml/aks-azure-ai-foundry` | [bicep/main.bicep](../ai-ml/aks-azure-ai-foundry/bicep/main.bicep), [variables.tf](../ai-ml/aks-azure-ai-foundry/terraform/variables.tf) |
| `ai-ml/azure-ai-foundry-agent-baseline` | [variables.tf](../ai-ml/azure-ai-foundry-agent-baseline/terraform/variables.tf) |
| `ai-ml/azure-ai-foundry-rag` | [variables.tf](../ai-ml/azure-ai-foundry-rag/terraform/variables.tf) |
| `ai-ml/azure-openai-chat-baseline` | [bicep/main.bicep](../ai-ml/azure-openai-chat-baseline/bicep/main.bicep), [variables.tf](../ai-ml/azure-openai-chat-baseline/terraform/variables.tf) |
| `ai-ml/document-intelligence-pipeline` | [document-intelligence-pipeline.tf](../ai-ml/document-intelligence-pipeline/terraform/document-intelligence-pipeline.tf), [bicep/main.bicep](../ai-ml/document-intelligence-pipeline/bicep/main.bicep) |
| `ai-ml/multimodal-vision-language` | [Bicep model inputs](../ai-ml/multimodal-vision-language/bicep/main.bicep), [Terraform model inputs](../ai-ml/multimodal-vision-language/terraform/variables.tf) |
| `ai-ml/openai-apim-gateway` | [bicep/main.bicep](../ai-ml/openai-apim-gateway/bicep/main.bicep), [openai-apim-gateway.tf](../ai-ml/openai-apim-gateway/terraform/openai-apim-gateway.tf) |
| `ai-ml/openai-assistants` | [bicep/main.bicep](../ai-ml/openai-assistants/bicep/main.bicep), [openai-assistants.tf](../ai-ml/openai-assistants/terraform/openai-assistants.tf) |
| `industry/retail-personalization` | [bicep/main.bicep](../industry/retail-personalization/bicep/main.bicep), [retail-personalization.tf](../industry/retail-personalization/terraform/retail-personalization.tf) |

The [model inventory](../ai-ml/MODEL_INVENTORY.md#quarterly-review) records suggested replacements, regional availability and the quarterly review procedure. The chat baseline Bicep workload parameters enable the regional model deployments. Its original JSON sample deploys the resource group. The Document Intelligence Bicep model is also opt-in.

## Python example dependency updates

All eight flagged requirements were updated. The Batch caller was migrated to the SDK v16 API and the default chat caller to the v1 Azure endpoint with refreshing credentials. The SDK tests exercise requests against a local HTTP server. [Chat tests](../ai-ml/azure-openai-chat-baseline/examples/tests/) · [Batch tests](../compute/batch-processing-azure-batch/examples/tests/) · [Stream Analytics tests](../data/real-time-analytics-stream-analytics/examples/tests/)

| Example manifest | Package | Previous pin | Tested replacement |
| --- | --- | --- | --- |
| [Chat baseline](../ai-ml/azure-openai-chat-baseline/examples/requirements.txt) | `azure-keyvault-secrets` | 4.7.0 | [4.12.0](https://pypi.org/project/azure-keyvault-secrets/4.12.0/) |
| [Chat baseline](../ai-ml/azure-openai-chat-baseline/examples/requirements.txt) | `azure-storage-blob` | 12.19.0 | [12.31.1](https://pypi.org/project/azure-storage-blob/12.31.1/) |
| [Chat baseline](../ai-ml/azure-openai-chat-baseline/examples/requirements.txt) | `azure-cosmos` | 4.5.1 | [4.17.1](https://pypi.org/project/azure-cosmos/4.17.1/) |
| [Chat baseline](../ai-ml/azure-openai-chat-baseline/examples/requirements.txt) | `azure-search-documents` | 11.4.0 | [12.1.0](https://pypi.org/project/azure-search-documents/12.1.0/) |
| [Chat baseline](../ai-ml/azure-openai-chat-baseline/examples/requirements.txt) | `azure-monitor-opentelemetry` | 1.2.0 | [1.8.12](https://pypi.org/project/azure-monitor-opentelemetry/1.8.12/) |
| [Chat baseline](../ai-ml/azure-openai-chat-baseline/examples/requirements.txt) | `openai` | 1.109.1 | [3.66.0](https://pypi.org/project/openai/3.66.0/) |
| [Batch job](../compute/batch-processing-azure-batch/examples/requirements.txt) | `azure-batch` | 14.2.0 | [16.0.0](https://pypi.org/project/azure-batch/16.0.0/) |
| [Stream Analytics](../data/real-time-analytics-stream-analytics/examples/requirements.txt) | `azure-eventhub` | 5.11.5 | [5.15.1](https://pypi.org/project/azure-eventhub/5.15.1/) |
