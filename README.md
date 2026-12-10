# Azure Architecture IaC Catalog

> **Built with [IBM Bob](https://www.ibm.com/products/ibm-bob)** — the majority of the implementations, documentation, IaC validation, and tracking in this repository were generated and maintained by IBM Bob, an AI software engineering assistant. Bob scaffolded each pattern, wrote and validated Terraform and Bicep, authored README and ARCHITECTURE docs, and managed all Git commits end-to-end with minimal human intervention.

This repository contains Azure infrastructure starters in Terraform and Bicep. All 279 starter folders have both Terraform and Bicep entry points and are registered under 287 catalog IDs. The article inventory tracks 505 Microsoft Learn pages. Of 206 architecture scenarios, 72 have a confirmed starter relationship and 134 have an identified implementation gap.

Browse the [companion site](https://cterpening.github.io/azure-architecture-starter-site/) for reviewed starter links alongside their Microsoft Learn architecture articles.

The [Architecture Center coverage table](catalog/architecture-center-coverage.md) lists each concrete architecture, its Terraform and Bicep entry status, and remaining implementation gaps. The [full inventory](catalog/architecture-center-inventory.json) also includes the guidance pages from Microsoft Learn, source redirects, per-language implementation evidence, and unresolved historical sources.

The [local repository audit](catalog/repository-audit.md) records Terraform, Bicep, application and file checks, their results, and the commands to repeat them.

Before upgrading an existing Terraform deployment, check its starter’s provider pin, back up the state, and compare the plan with the expected authorization, diagnostic and resource-ID changes. [AzureRM upgrade and local test instructions](catalog/terraform-provider-review.md#upgrading-an-existing-installation)

Of the 279 starters, 237 have a locally verified Azure Verified Modules alternative. There are 218 Terraform variants and 223 Bicep variants, including 204 starters with both. Open a starter README for the test commands and existing-deployment guidance. The [AVM assessment](catalog/avm-assessment.md) records the exact module pins and explains each coverage gap.

## Repository Goals

- Faithfully implement published Azure Architecture Center reference architectures (marked `origin: azure-architecture-center`)
- Supplement with high-quality custom IaC patterns for services and scenarios not covered by the site (marked `origin: custom`)
- Preserve the original Microsoft Learn source link for every site-sourced pattern
- Group solutions into consistent category folders
- Track implementation status in a machine-readable catalog (`catalog/azure-architecture-catalog.yaml`)
- Provide detailed documentation in each solution folder

## Refreshing an existing starter

Follow the [starter refresh runbook and validation checklist](STARTER_VALIDATION.md) for the Terraform and Bicep pair. It covers how to split the work across Codex sessions, run checks, document evidence, and land verified changes on `main`. Use [the backlog](BACKLOG.md) for gaps and blocked work.

## Folder Convention

```text
<category>/<slug>/         # azure-architecture-center patterns (site-sourced)
  terraform/main.tf
  bicep/main.bicep
  README.md
  ARCHITECTURE.md

custom/<category>/<slug>/  # custom patterns (not from an Architecture Center article)
  terraform/main.tf
  bicep/main.bicep
  README.md
  ARCHITECTURE.md

catalog/
  azure-architecture-catalog.yaml
```

Open the starter README to choose an implementation. For native Terraform, enter the starter’s `terraform/` directory before running `terraform init` and `terraform plan`. If a command uses `terraform -chdir=terraform`, run it from the starter folder containing the README. Bicep lives in `bicep/`. Starters with Azure Verified Modules also have `AVM_Terraform/`, `AVM_Bicep/`, or both. The [Hub-spoke starter](networking/hub-spoke-topology/README.md#choose-a-starter) shows all four choices.

**New patterns** that implement a specific Azure Architecture Center article go in `<category>/<slug>/` with `origin: azure-architecture-center`.
**New patterns** that are not sourced from a specific article go in `custom/<category>/<slug>/` with `origin: custom`.
Existing custom entries in the standard category folders are grandfathered in place.

### Existing Terraform deployments

The native Terraform working directory moved from each starter’s top level to `terraform/`. For an existing deployment, back up your state and retain the workspace, backend settings and dependency lock file. Update pipeline working directories, custom variable-file paths and any module `source` paths that previously pointed at the starter directory.

For a remote backend, initialize the new directory against the same backend and state key, then select the original workspace. For local state, make the existing state available from the new working directory. With the default local backend, move `terraform.tfstate`, its backup and any named-workspace `terraform.tfstate.d/` directory together. Bring your local `.terraform.lock.hcl` and variable files into `terraform/` as well. For a custom local backend, verify where its configured path resolves from the new directory. Run `terraform state list` and review `terraform plan` against that state before applying.

## Categories

Standard category folders (site-sourced patterns):

- `integration/` - messaging, integration, event-driven, and workflow patterns
- `data/` - analytics, storage, data platform, and streaming patterns
- `ai-ml/` - AI, ML, generative AI, and intelligent app patterns
- `networking/` - network topology, connectivity, and edge patterns
- `security/` - identity, governance, compliance, and security patterns
- `web/` - web apps, APIs, and front-end delivery patterns
- `compute/` - virtual machines, containers, batch, and general compute patterns
- `devops/` - platform engineering, CI/CD, operations, and deployment patterns
- `hybrid/` - hybrid, multicloud, and edge deployment patterns
- `industry/` - industry-specific and vertical solution patterns
- `custom/` - patterns authored independently — see [`custom/README.md`](custom/README.md)

## Status Model

Catalog entries should use one of these statuses:

- `implemented`
- `in-progress`
- `planned`
- `blocked`
- `not-started`

## Current Index

Select a title to open the starter README and choose a Terraform or Bicep implementation. The index covers all 279 registered starter folders. Some folders appear under more than one historical title. For coverage by language and the scope of each match, use the [Architecture Center inventory](catalog/architecture-center-coverage.md).

| Title | Category | Status | Path | Source |
| --- | --- | --- | --- | --- |
| [Event Hubs and Azure Functions - Performance and Scale](integration/event-hubs-functions-performance/README.md) | integration | ✅ implemented | `integration/event-hubs-functions-performance/` | [Custom repository starter](catalog/starter-provenance-review.json) |
| [Basic Web Application on Azure](web/basic-web-application/README.md) | web | ✅ implemented | `web/basic-web-application/` | [Basic web application](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/basic-web-app) |
| [Serverless API with Azure Functions and API Management](integration/serverless-api/README.md) | integration | ✅ implemented | `integration/serverless-api/` | [Serverless web application](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/serverless/web-app) |
| [Static Website with Azure Static Web Apps](web/static-website/README.md) | web | ✅ implemented | `web/static-website/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Azure Kubernetes Service (AKS) Baseline Architecture](compute/aks-baseline/README.md) | compute | ✅ implemented | `compute/aks-baseline/` | [Baseline architecture for an AKS cluster](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks) |
| [Hub-spoke Network Topology](networking/hub-spoke-topology/README.md) | networking | ✅ implemented | `networking/hub-spoke-topology/` | [Hub-spoke](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hub-spoke) |
| [Multi-Region Web Application on Azure](web/multi-region-web-app/README.md) | web | ✅ implemented | `web/multi-region-web-app/` | [Multi-region web application](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/multi-region) |
| [Event-Driven Architecture on Azure](integration/event-driven-architecture/README.md) | integration | ✅ implemented | `integration/event-driven-architecture/` | [Event-driven architecture style](https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven) |
| [Data lake with Azure Data Lake Storage](data/data-lake-with-azure-data-lake-storage/README.md) | data | ✅ implemented | `data/data-lake-with-azure-data-lake-storage/` | [Data lake with Azure Data Lake Storage](https://learn.microsoft.com/en-us/azure/architecture/data-guide/scenarios/data-lake) |
| [CI/CD Pipeline with Azure DevOps](devops/cicd-pipeline-azure-devops/README.md) | devops | ✅ implemented | `devops/cicd-pipeline-azure-devops/` | [DevOps baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/devops-dotnet-baseline) |
| [Azure OpenAI Chat Baseline](ai-ml/azure-openai-chat-baseline/README.md) | ai-ml | ✅ implemented | `ai-ml/azure-openai-chat-baseline/` | [Azure OpenAI chat baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-openai-e2e-chat) |
| [Real-time Analytics with Stream Analytics](data/real-time-analytics-stream-analytics/README.md) | data | ✅ implemented | `data/real-time-analytics-stream-analytics/` | [Stream processing with Azure Stream Analytics](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/data/stream-processing-stream-analytics) |
| [Secure Hybrid Network](networking/secure-hybrid-network/README.md) | networking | ✅ implemented | `networking/secure-hybrid-network/` | [Network DMZ between Azure and on-premises](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz) |
| [Batch Processing with Azure Batch](compute/batch-processing-azure-batch/README.md) | compute | ✅ implemented | `compute/batch-processing-azure-batch/` | [Azure Batch overview](https://learn.microsoft.com/en-us/azure/batch/batch-technical-overview) |
| [API Gateway with Azure Application Gateway](integration/api-gateway-application-gateway/README.md) | integration | ✅ implemented | `integration/api-gateway-application-gateway/` | [API Gateway for Microservices](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway) |
| [IoT Solution with IoT Hub](industry/iot-hub-architecture/README.md) | industry | ✅ implemented | `industry/iot-hub-architecture/` | [Azure IoT reference architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/iot) |
| [MLOps v2 on Azure](ai-ml/mlops-v2/README.md) | ai-ml | ✅ implemented | `ai-ml/mlops-v2/` | [Machine learning operations (MLOps) v2](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/machine-learning-operations-v2) |
| [SAP on Azure](industry/sap-on-azure/README.md) | industry | ✅ implemented | `industry/sap-on-azure/` | [SAP on Azure Architecture Guide](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/sap/sap-overview) |
| [Azure Arc Hybrid Management](industry/azure-arc/README.md) | hybrid | ✅ implemented | `industry/azure-arc/` | [Azure Arc-enabled Kubernetes with GitOps](https://learn.microsoft.com/en-us/azure/architecture/hybrid/arc-hybrid-kubernetes) |
| [Gaming Backend Services](industry/gaming-backend/README.md) | industry | ✅ implemented | `industry/gaming-backend/` | [Azure multiplayer game backend](https://learn.microsoft.com/en-us/gaming/azure/reference-architectures/multiplayer) |
| [Zero Trust Network with Azure Firewall Premium](security/zero-trust-network-firewall/README.md) | security | ✅ implemented | `security/zero-trust-network-firewall/` | [Zero-trust network for web applications](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall) |
| [AKS Microservices with Istio Service Mesh](compute/aks-microservices-service-mesh/README.md) | compute | ✅ implemented | `compute/aks-microservices-service-mesh/` | [Microservices on AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices) |
| [AKS Secure Baseline for PCI-DSS](compute/aks-secure-baseline-pci/README.md) | compute | ✅ implemented | `compute/aks-secure-baseline-pci/` | [AKS regulated cluster for PCI-DSS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-pci/aks-pci-intro) |
| [AKS with Azure AI Foundry — GenAI Workloads on Kubernetes](ai-ml/aks-azure-ai-foundry/README.md) | ai-ml | ✅ implemented | `ai-ml/aks-azure-ai-foundry/` | [Azure OpenAI chat baseline landing zone](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone) |
| [Azure AI Foundry Agent Service Baseline](ai-ml/azure-ai-foundry-agent-baseline/README.md) | ai-ml | ✅ implemented | `ai-ml/azure-ai-foundry-agent-baseline/` | [Azure AI Foundry Agent Service Baseline](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone) |
| [Azure AI Foundry RAG with Azure AI Search](ai-ml/azure-ai-foundry-rag/README.md) | ai-ml | ✅ implemented | `ai-ml/azure-ai-foundry-rag/` | [RAG solution design guide](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/rag-solution-design-and-evaluation-guide) |
| [Private Endpoint Hub — Landing Zone Connectivity](networking/private-endpoint-hub/README.md) | networking | ✅ implemented | `networking/private-endpoint-hub/` | [Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) |
| [Azure Container Apps Microservices](compute/container-apps-microservices/README.md) | compute | ✅ implemented | `compute/container-apps-microservices/` | [Microservices with Container Apps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps) |
| [Azure API Management with Developer Portal](integration/apim-developer-portal/README.md) | integration | ✅ implemented | `integration/apim-developer-portal/` | [APIM landing zone accelerator](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/integration/app-gateway-internal-api-management-function) |
| [Azure Virtual Desktop Enterprise](compute/azure-virtual-desktop/README.md) | compute | ✅ implemented | `compute/azure-virtual-desktop/` | [AVD for the enterprise](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/wvd/windows-virtual-desktop) |
| [Azure Cosmos DB Multi-Region Write](data/cosmos-db-multi-region/README.md) | data | ✅ implemented | `data/cosmos-db-multi-region/` | [Globally distributed apps with Cosmos DB](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/globally-distributed-mission-critical-applications-using-cosmos-db) |
| [Azure Synapse Analytics End-to-End](data/synapse-analytics-end-to-end/README.md) | data | ✅ implemented | `data/synapse-analytics-end-to-end/` | [Synapse Analytics end-to-end](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end) |
| [Azure Service Bus Messaging Patterns](integration/service-bus-messaging/README.md) | integration | ✅ implemented | `integration/service-bus-messaging/` | [Enterprise messaging with Service Bus](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/enterprise-integration/queues-events) |
| [Azure App Service Landing Zone](web/app-service-landing-zone/README.md) | web | ✅ implemented | `web/app-service-landing-zone/` | [App Service baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant) |
| [Azure SQL Managed Instance](database/sql-managed-instance/README.md) | database | ✅ implemented | `database/sql-managed-instance/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Microsoft Fabric Analytics Platform](data/microsoft-fabric-analytics/README.md) | data | ✅ implemented | `data/microsoft-fabric-analytics/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) · [Federated access implementation](data/microsoft-fabric-analytics/README.md) |
| [Azure Red Hat OpenShift](compute/azure-red-hat-openshift/README.md) | compute | ✅ implemented | `compute/azure-red-hat-openshift/` | [ARO reference architecture](https://learn.microsoft.com/en-us/azure/openshift/intro-openshift) |
| [Azure Spring Apps Enterprise ⚠️ (retiring 2028)](compute/azure-spring-apps/README.md) | compute | ✅ implemented | `compute/azure-spring-apps/` | [Azure Spring Apps docs](https://learn.microsoft.com/en-us/azure/spring-apps/) |
| [Azure Kubernetes Fleet Manager](compute/aks-fleet-manager/README.md) | compute | ✅ implemented | `compute/aks-fleet-manager/` | [AKS Fleet Manager overview](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/overview) |
| [Azure Digital Twins IoT Analytics](industry/azure-digital-twins/README.md) | industry | ✅ implemented | `industry/azure-digital-twins/` | [Azure Digital Twins docs](https://learn.microsoft.com/en-us/azure/digital-twins/) |
| [Azure Communication Services](integration/azure-communication-services/README.md) | integration | ✅ implemented | `integration/azure-communication-services/` | [ACS overview](https://learn.microsoft.com/en-us/azure/communication-services/overview) |
| [Azure Confidential Computing](security/confidential-computing/README.md) | security | ✅ implemented | `security/confidential-computing/` | [Confidential Computing overview](https://learn.microsoft.com/en-us/azure/confidential-computing/overview) |
| [Azure DNS Private Resolver](networking/dns-private-resolver/README.md) | networking | ✅ implemented | `networking/dns-private-resolver/` | [DNS Private Resolver overview](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview) |
| [Azure Monitor SIEM with Sentinel](security/azure-sentinel-siem/README.md) | security | ✅ implemented | `security/azure-sentinel-siem/` | [Microsoft Sentinel overview](https://learn.microsoft.com/en-us/azure/sentinel/overview) |
| [Azure Policy Governance Landing Zone](security/policy-governance-landing-zone/README.md) | security | ✅ implemented | `security/policy-governance-landing-zone/` | [Azure Policy overview](https://learn.microsoft.com/en-us/azure/governance/policy/overview) |
| [Azure Backup and Disaster Recovery](devops/backup-disaster-recovery/README.md) | devops | ✅ implemented | `devops/backup-disaster-recovery/` | [Azure Backup docs](https://learn.microsoft.com/en-us/azure/backup/backup-overview) |
| [Azure Mission-Critical Baseline](reliability/mission-critical-baseline/README.md) | reliability | ✅ implemented | `reliability/mission-critical-baseline/` | [Mission-Critical Baseline on Azure](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro) |
| [Azure Front Door + WAF Global Ingress](networking/front-door-waf/README.md) | networking | ✅ implemented | `networking/front-door-waf/` | [Azure Front Door with WAF](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/firewall-application-gateway) |
| [Azure Data Factory ETL Pipeline](data/data-factory-etl/README.md) | data | ✅ implemented | `data/data-factory-etl/` | [ETL on Azure](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl) |
| [Azure Databricks Delta Lake](data/databricks-delta-lake/README.md) | data | ✅ implemented | `data/databricks-delta-lake/` | [Modern analytics with Azure Databricks](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture) |
| [Azure Cache for Redis](data/azure-cache-redis/README.md) | data | ✅ implemented | `data/azure-cache-redis/` | [Caching guidance on Azure](https://learn.microsoft.com/en-us/azure/architecture/best-practices/caching) |
| [Azure Logic Apps Enterprise Integration](integration/logic-apps-enterprise/README.md) | integration | ✅ implemented | `integration/logic-apps-enterprise/` | [Basic enterprise integration](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/enterprise-integration/basic-enterprise-integration) |
| [Azure SQL Database Elastic Pools](database/sql-elastic-pools/README.md) | database | ✅ implemented | `database/sql-elastic-pools/` | [Azure SQL elastic pools](https://learn.microsoft.com/en-us/azure/azure-sql/database/elastic-pool-overview) |
| [Microservices with Dapr on AKS](compute/aks-dapr-microservices/README.md) | compute | ✅ implemented | `compute/aks-dapr-microservices/` | [Advanced AKS microservices architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices-advanced) |
| [Azure OpenAI with APIM Token Throttling](ai-ml/openai-apim-gateway/README.md) | ai-ml | ✅ implemented | `ai-ml/openai-apim-gateway/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) · [Verified monitoring workflow](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-monitoring) |
| [Azure Cosmos DB for PostgreSQL (Citus)](database/cosmos-db-postgresql/README.md) | database | ✅ implemented | `database/cosmos-db-postgresql/` | [Cosmos DB for PostgreSQL](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/introduction) |
| [Azure Event Grid Event-Driven Architecture](integration/event-grid-driven/README.md) | integration | ✅ implemented | `integration/event-grid-driven/` | [Event-driven architecture style](https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven) |
| [Azure VMware Solution (AVS)](hybrid/azure-vmware-solution/README.md) | hybrid | ✅ implemented | `hybrid/azure-vmware-solution/` | [AVS landing zone](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-vmware-solution-foundation-landing-zone) |
| [Azure Stack HCI](hybrid/azure-stack-hci/README.md) | hybrid | ✅ implemented | `hybrid/azure-stack-hci/` | [Azure Stack HCI baseline](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-stack-hci-baseline) |
| [Azure Data Explorer (Kusto) Analytics](data/azure-data-explorer/README.md) | data | ✅ implemented | `data/azure-data-explorer/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Azure AI Search Semantic + Vector RAG](ai-ml/ai-search-vector-rag/README.md) | ai-ml | ✅ implemented | `ai-ml/ai-search-vector-rag/` | [RAG with Azure AI Search](https://learn.microsoft.com/en-us/azure/search/retrieval-augmented-generation-overview) |
| [Azure Landing Zone (Enterprise Scale)](governance/enterprise-scale-landing-zone/README.md) | governance | ✅ implemented | `governance/enterprise-scale-landing-zone/` | [ALZ conceptual architecture](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/enterprise-scale/architecture) |
| [SWIFT Connectivity on Azure](industry/swift-on-azure/README.md) | industry | ✅ implemented | `industry/swift-on-azure/` | [SWIFT CSP-CSCF on Azure](https://learn.microsoft.com/en-us/azure/compliance/offerings/offering-swift-cscp) |
| [Azure Healthcare APIs (FHIR)](industry/healthcare-apis-fhir/README.md) | industry | ✅ implemented | `industry/healthcare-apis-fhir/` | [Azure Health Data Services](https://learn.microsoft.com/en-us/azure/healthcare-apis/healthcare-apis-overview) |
| [Azure Kubernetes Service with KEDA](compute/aks-keda-autoscaling/README.md) | compute | ✅ implemented | `compute/aks-keda-autoscaling/` | [KEDA on AKS](https://learn.microsoft.com/en-us/azure/aks/keda-about) |
| [Azure Container Registry with Geo-Replication](devops/container-registry-geo-replication/README.md) | devops | ✅ implemented | `devops/container-registry-geo-replication/` | [ACR geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication) |
| [Azure App Configuration with Feature Flags](devops/app-configuration-feature-flags/README.md) | devops | ✅ implemented | `devops/app-configuration-feature-flags/` | [Azure App Configuration overview](https://learn.microsoft.com/en-us/azure/azure-app-configuration/overview) |
| [Azure NAT Gateway Secure Egress](networking/nat-gateway-secure-egress/README.md) | networking | ✅ implemented | `networking/nat-gateway-secure-egress/` | [Azure NAT Gateway overview](https://learn.microsoft.com/en-us/azure/nat-gateway/nat-overview) |
| [Azure Database for PostgreSQL Flexible Server](database/postgresql-flexible-server/README.md) | database | ✅ implemented | `database/postgresql-flexible-server/` | [PostgreSQL Flexible Server overview](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/overview) |
| [Azure Notification Hubs Mobile Push](integration/notification-hubs-mobile-push/README.md) | integration | ✅ implemented | `integration/notification-hubs-mobile-push/` | [Azure Notification Hubs overview](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview) |
| [Azure Static Web Apps with Blob + CDN](web/static-web-apps-cdn/README.md) | web | ✅ implemented | `web/static-web-apps-cdn/` | [Azure Static Web Apps overview](https://learn.microsoft.com/en-us/azure/static-web-apps/overview) |
| [Azure AI Document Intelligence](ai-ml/ai-document-intelligence/README.md) | ai-ml | ✅ implemented | `ai-ml/ai-document-intelligence/` | [Azure AI Document Intelligence](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/) |
| [Azure Machine Learning Batch Inference Pipeline](ai-ml/aml-batch-inference/README.md) | ai-ml | ✅ implemented | `ai-ml/aml-batch-inference/` | [AML batch endpoints](https://learn.microsoft.com/en-us/azure/machine-learning/concept-endpoints-batch) |
| [LLM Fine-Tuning on Azure AI Foundry](ai-ml/ai-foundry-llm-fine-tuning/README.md) | ai-ml | ✅ implemented | `ai-ml/ai-foundry-llm-fine-tuning/` | [Fine-tune models in AI Foundry](https://learn.microsoft.com/en-us/azure/ai-studio/concepts/fine-tuning-overview) |
| [Responsible AI Governance Dashboard](ai-ml/responsible-ai-dashboard/README.md) | ai-ml | ✅ implemented | `ai-ml/responsible-ai-dashboard/` | [RAI dashboard overview](https://learn.microsoft.com/en-us/azure/machine-learning/concept-responsible-ai-dashboard) |
| [Multi-Modal AI — Vision + Language](ai-ml/multimodal-vision-language/README.md) | ai-ml | ✅ implemented | `ai-ml/multimodal-vision-language/` | [GPT-4o vision](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/gpt-with-vision) |
| [Azure Container Instances](compute/container-instances/README.md) | compute | ✅ implemented | `compute/container-instances/` | [ACI overview](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview) |
| [Azure Functions Premium — Event-Driven](compute/functions-premium-event-driven/README.md) | compute | ✅ implemented | `compute/functions-premium-event-driven/` | [Functions Premium plan](https://learn.microsoft.com/en-us/azure/azure-functions/functions-premium-plan) |
| [Azure Service Fabric Stateful Microservices](compute/service-fabric-stateful/README.md) | compute | ✅ implemented | `compute/service-fabric-stateful/` | [Service Fabric overview](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-overview) |
| [Azure Batch HPC Rendering Farm](compute/azure-batch-rendering/README.md) | compute | ✅ implemented | `compute/azure-batch-rendering/` | [Azure Batch overview](https://learn.microsoft.com/en-us/azure/batch/batch-technical-overview) |
| [Microsoft Purview Data Governance](data/purview-data-governance/README.md) | data | ✅ implemented | `data/purview-data-governance/` | [Microsoft Purview overview](https://learn.microsoft.com/en-us/azure/purview/overview) |
| [Event Hubs Kafka Endpoint](data/event-hubs-kafka/README.md) | data | ✅ implemented | `data/event-hubs-kafka/` | [Event Hubs for Kafka](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-for-kafka-ecosystem-overview) |
| [Azure Stream Analytics + Power BI](data/stream-analytics-powerbi/README.md) | data | ✅ implemented | `data/stream-analytics-powerbi/` | [Stream Analytics overview](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-introduction) |
| [Virtual WAN Hub-and-Spoke at Scale](networking/virtual-wan-hub-spoke/README.md) | networking | ✅ implemented | `networking/virtual-wan-hub-spoke/` | [Azure Virtual WAN overview](https://learn.microsoft.com/en-us/azure/virtual-wan/virtual-wan-about) |
| [ExpressRoute + VPN Failover](networking/expressroute-vpn-failover/README.md) | networking | ✅ implemented | `networking/expressroute-vpn-failover/` | [ER + VPN coexistence](https://learn.microsoft.com/en-us/azure/expressroute/expressroute-howto-coexist-resource-manager) |
| [Azure DDoS Protection Standard](networking/ddos-protection/README.md) | networking | ✅ implemented | `networking/ddos-protection/` | [Azure DDoS Protection](https://learn.microsoft.com/en-us/azure/ddos-protection/ddos-protection-overview) |
| [Azure Key Vault + Managed HSM](security/key-vault-managed-hsm/README.md) | security | ✅ implemented | `security/key-vault-managed-hsm/` | [Azure Key Vault overview](https://learn.microsoft.com/en-us/azure/key-vault/general/overview) |
| [Microsoft Entra External ID (B2C)](security/entra-external-id-b2c/README.md) | security | ✅ implemented | `security/entra-external-id-b2c/` | [Entra External ID overview](https://learn.microsoft.com/en-us/azure/active-directory-b2c/overview) |
| [PIM + Conditional Access](security/pim-conditional-access/README.md) | security | ✅ implemented | `security/pim-conditional-access/` | [Azure AD PIM](https://learn.microsoft.com/en-us/azure/active-directory/privileged-identity-management/pim-configure) |
| [Azure API Center — API Governance Catalog](web/api-center/README.md) | web | ✅ implemented | `web/api-center/` | [Azure API Center overview](https://learn.microsoft.com/en-us/azure/api-center/overview) |
| [Azure SignalR Service — Real-Time Web](web/signalr-realtime/README.md) | web | ✅ implemented | `web/signalr-realtime/` | [Azure SignalR Service overview](https://learn.microsoft.com/en-us/azure/azure-signalr/signalr-overview) |
| [App Gateway WAF v2](web/app-gateway-waf-v2/README.md) | web | ✅ implemented | `web/app-gateway-waf-v2/` | [Application Gateway WAF](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview) |
| [Azure SQL Hyperscale](database/sql-hyperscale/README.md) | database | ✅ implemented | `database/sql-hyperscale/` | [SQL Hyperscale overview](https://learn.microsoft.com/en-us/azure/azure-sql/database/service-tier-hyperscale) |
| [Azure Database for MySQL Flexible Server](database/mysql-flexible-server/README.md) | database | ✅ implemented | `database/mysql-flexible-server/` | [MySQL Flexible Server overview](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/overview) |
| [Azure Managed Redis (Premium)](database/managed-redis/README.md) | database | ✅ implemented | `database/managed-redis/` | [Azure Cache for Redis overview](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-overview) |
| [Azure Data Share — Cross-Tenant Sharing](integration/data-share/README.md) | integration | ✅ implemented | `integration/data-share/` | [Azure Data Share overview](https://learn.microsoft.com/en-us/azure/data-share/overview) |
| [Event Hubs Schema Registry](integration/event-hubs-schema-registry/README.md) | integration | ✅ implemented | `integration/event-hubs-schema-registry/` | [Event Hubs Schema Registry](https://learn.microsoft.com/en-us/azure/event-hubs/schema-registry-overview) |
| [Retail Personalization Engine](industry/retail-personalization/README.md) | industry | ✅ implemented | `industry/retail-personalization/` | [Azure AI Search + Cosmos](https://learn.microsoft.com/en-us/azure/architecture/industries/retail) |
| [Finance — Payment Processing and Fraud Detection](industry/finance-payment-fraud/README.md) | industry | ✅ implemented | `industry/finance-payment-fraud/` | [Azure for Financial Services](https://learn.microsoft.com/en-us/azure/architecture/industries/finance) |
| [Connected Factory / Industry 4.0](industry/connected-factory-iiot/README.md) | industry | ✅ implemented | `industry/connected-factory-iiot/` | [Azure IoT Hub overview](https://learn.microsoft.com/en-us/azure/iot-hub/iot-concepts-and-iot-hub) |
| [Azure CycleCloud HPC on Azure](hpc/cyclecloud-hpc/README.md) | hpc | ✅ implemented | `hpc/cyclecloud-hpc/` | [Azure CycleCloud overview](https://learn.microsoft.com/en-us/azure/cyclecloud/overview) |
| [Azure Container Apps Jobs](compute/container-apps-jobs/README.md) | compute | ✅ implemented | `compute/container-apps-jobs/` | [Container Apps Jobs](https://learn.microsoft.com/en-us/azure/container-apps/jobs) |
| [Azure Managed Grafana](devops/managed-grafana/README.md) | devops | ✅ implemented | `devops/managed-grafana/` | [Azure Managed Grafana](https://learn.microsoft.com/en-us/azure/managed-grafana/overview) |
| [Azure Load Testing](devops/azure-load-testing/README.md) | devops | ✅ implemented | `devops/azure-load-testing/` | [Azure Load Testing overview](https://learn.microsoft.com/en-us/azure/load-testing/overview-what-is-azure-load-testing) |
| [Azure Arc-Enabled Kubernetes](hybrid/arc-enabled-kubernetes/README.md) | hybrid | ✅ implemented | `hybrid/arc-enabled-kubernetes/` | [Arc-enabled Kubernetes](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/overview) |
| [Azure Service Bus Premium](integration/service-bus-premium/README.md) | integration | ✅ implemented | `integration/service-bus-premium/` | [Service Bus Premium](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-premium-messaging) |
| [Azure OpenAI Assistants API](ai-ml/openai-assistants/README.md) | ai-ml | ✅ implemented | `ai-ml/openai-assistants/` | [Azure OpenAI Assistants](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/assistants) |
| [Azure Cosmos DB Synapse Link](data/cosmos-db-synapse-link/README.md) | data | ✅ implemented | `data/cosmos-db-synapse-link/` | [Cosmos DB Synapse Link](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link) |
| [Azure Front Door + Private Link](networking/front-door-private-link/README.md) | networking | ✅ implemented | `networking/front-door-private-link/` | [Front Door Private Link](https://learn.microsoft.com/en-us/azure/frontdoor/private-link) |
| [Azure Monitor Baseline](devops/azure-monitor-baseline/README.md) | devops | ✅ implemented | `devops/azure-monitor-baseline/` | [Azure Monitor overview](https://learn.microsoft.com/en-us/azure/azure-monitor/overview) |
| [Azure Backup + Recovery Services Vault](devops/backup-recovery-vault/README.md) | devops | ✅ implemented | `devops/backup-recovery-vault/` | [Azure Backup overview](https://learn.microsoft.com/en-us/azure/backup/backup-overview) |
| [Azure Site Recovery](devops/site-recovery/README.md) | devops | ✅ implemented | `devops/site-recovery/` | [Site Recovery overview](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview) |
| [Azure Communication Services](integration/communication-services/README.md) | integration | ✅ implemented | `integration/communication-services/` | [ACS overview](https://learn.microsoft.com/en-us/azure/communication-services/overview) |
| [Azure Event Grid MQTT Namespace](integration/event-grid-mqtt/README.md) | integration | ✅ implemented | `integration/event-grid-mqtt/` | [Event Grid MQTT overview](https://learn.microsoft.com/en-us/azure/event-grid/mqtt-overview) |
| [Azure Arc-Enabled SQL Server](hybrid/arc-enabled-sql/README.md) | hybrid | ✅ implemented | `hybrid/arc-enabled-sql/` | [Arc SQL Server overview](https://learn.microsoft.com/en-us/azure/azure-arc/servers/overview) |
| [Azure Container Apps with Dapr](compute/container-apps-dapr/README.md) | compute | ✅ implemented | `compute/container-apps-dapr/` | [Container Apps Dapr overview](https://learn.microsoft.com/en-us/azure/container-apps/dapr-overview) |
| [Azure CDN + Blob Static Site](web/cdn-blob-static-site/README.md) | web | ✅ implemented | `web/cdn-blob-static-site/` | [CDN with Storage](https://learn.microsoft.com/en-us/azure/cdn/cdn-create-a-storage-account-with-cdn) |
| [AKS Workload Identity](compute/aks-workload-identity/README.md) | compute | ✅ implemented | `compute/aks-workload-identity/` | [AKS Workload Identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview) |
| [Azure AI Content Safety](ai-ml/ai-content-safety/README.md) | ai-ml | ✅ implemented | `ai-ml/ai-content-safety/` | [AI Content Safety overview](https://learn.microsoft.com/en-us/azure/ai-services/content-safety/overview) |
| [Azure Policy + Defender for Cloud](security/defender-for-cloud/README.md) | security | ✅ implemented | `security/defender-for-cloud/` | [Defender for Cloud overview](https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-cloud-introduction) |
| [Azure Spring Apps Standard (v2)](compute/azure-spring-apps-v2/README.md) | compute | ✅ implemented | `compute/azure-spring-apps-v2/` | [Azure Spring Apps overview](https://learn.microsoft.com/en-us/azure/spring-apps/overview) |
| [Azure NetApp Files](storage/azure-netapp-files/README.md) | storage | ✅ implemented | `storage/azure-netapp-files/` | [Azure NetApp Files documentation](https://learn.microsoft.com/en-us/azure/azure-netapp-files/) |
| [Azure Databricks Unity Catalog](data/databricks-unity-catalog/README.md) | data | ✅ implemented | `data/databricks-unity-catalog/` | [Azure Databricks Unity Catalog](https://learn.microsoft.com/en-us/azure/databricks/data-governance/unity-catalog/) |
| [Azure AI Search (Semantic)](ai-ml/ai-search-semantic/README.md) | ai-ml | ✅ implemented | `ai-ml/ai-search-semantic/` | [Azure AI Search Semantic ranking](https://learn.microsoft.com/en-us/azure/search/semantic-search-overview) |
| [Azure Private DNS Zones](networking/private-dns-zones/README.md) | networking | ✅ implemented | `networking/private-dns-zones/` | [Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) |
| [Azure Traffic Manager](networking/traffic-manager/README.md) | networking | ✅ implemented | `networking/traffic-manager/` | [Azure Traffic Manager overview](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-overview) |
| [Azure Bastion](networking/azure-bastion/README.md) | networking | ✅ implemented | `networking/azure-bastion/` | [Azure Bastion overview](https://learn.microsoft.com/en-us/azure/bastion/bastion-overview) |
| [Azure Monitor Alerts + Action Groups](devops/monitor-alerts-action-groups/README.md) | devops | ✅ implemented | `devops/monitor-alerts-action-groups/` | [Azure Monitor overview](https://learn.microsoft.com/en-us/azure/azure-monitor/overview) |
| [Azure Service Health + Alerts](devops/service-health-alerts/README.md) | devops | ✅ implemented | `devops/service-health-alerts/` | [Azure Service Health overview](https://learn.microsoft.com/en-us/azure/service-health/overview) |
| [Azure Managed Grafana + Prometheus](devops/grafana-prometheus/README.md) | devops | ✅ implemented | `devops/grafana-prometheus/` | [Azure Managed Grafana overview](https://learn.microsoft.com/en-us/azure/managed-grafana/overview) |
| [Azure Web PubSub](web/azure-web-pubsub/README.md) | web | ✅ implemented | `web/azure-web-pubsub/` | [Azure Web PubSub overview](https://learn.microsoft.com/en-us/azure/azure-web-pubsub/overview) |
| [Azure API Management (Consumption SKU)](integration/apim-consumption/README.md) | integration | ✅ implemented | `integration/apim-consumption/` | [APIM Consumption tier](https://learn.microsoft.com/en-us/azure/api-management/api-management-features) |
| [Azure Functions Durable (Fan-out/Fan-in)](compute/functions-durable/README.md) | compute | ✅ implemented | `compute/functions-durable/` | [Durable Functions fan-out/fan-in](https://learn.microsoft.com/en-us/azure/azure-functions/durable/durable-functions-cloud-backup) |
| [Azure Logic Apps Standard (VNet Integrated)](integration/logic-apps-standard/README.md) | integration | ✅ implemented | `integration/logic-apps-standard/` | [Logic Apps Standard overview](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-overview) |
| [Azure Cosmos DB for NoSQL (Serverless)](data/cosmos-db-serverless/README.md) | data | ✅ implemented | `data/cosmos-db-serverless/` | [Azure Cosmos DB serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless) |
| [Azure Database for MariaDB ⚠️ (retiring 2025)](database/mariadb/README.md) | database | ✅ implemented | `database/mariadb/` | [Azure Database for MariaDB overview](https://learn.microsoft.com/en-us/azure/mariadb/overview) |
| [Azure IoT Central Application](industry/iot-central/README.md) | industry | ✅ implemented | `industry/iot-central/` | [Azure IoT Central overview](https://learn.microsoft.com/en-us/azure/iot-central/core/overview-iot-central) |
| [Azure Maps](industry/azure-maps/README.md) | industry | ✅ implemented | `industry/azure-maps/` | [Azure Maps overview](https://learn.microsoft.com/en-us/azure/azure-maps/about-azure-maps) |
| [Azure Cognitive Services Multi-Service](ai-ml/cognitive-services/README.md) | ai-ml | ✅ implemented | `ai-ml/cognitive-services/` | [Azure AI services overview](https://learn.microsoft.com/en-us/azure/ai-services/what-are-ai-services) |
| [Azure Bot Service](ai-ml/azure-bot-service/README.md) | ai-ml | ✅ implemented | `ai-ml/azure-bot-service/` | [Azure Bot Service overview](https://learn.microsoft.com/en-us/azure/bot-service/bot-service-overview) |
| [Azure Container Registry Premium (Geo-Replication)](devops/acr-premium/README.md) | devops | ✅ implemented | `devops/acr-premium/` | [ACR geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication) |
| [Azure Static Web Apps (Hybrid Rendering)](web/static-web-apps-hybrid/README.md) | web | ✅ implemented | `web/static-web-apps-hybrid/` | [SWA hybrid rendering](https://learn.microsoft.com/en-us/azure/static-web-apps/overview) |
| [Azure OpenAI Batch API](ai-ml/openai-batch/README.md) | ai-ml | ✅ implemented | `ai-ml/openai-batch/` | [Azure OpenAI Batch](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/batch) |
| [Azure Event Hubs Capture to ADLS Gen2](data/event-hubs-capture/README.md) | data | ✅ implemented | `data/event-hubs-capture/` | [Event Hubs Capture overview](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-capture-overview) |
| [Azure Service Bus Dead Letter Queue Processing](integration/service-bus-dlq/README.md) | integration | ✅ implemented | `integration/service-bus-dlq/` | [Service Bus DLQ](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-dead-letter-queues) |
| [Azure Monitor Workbooks](devops/monitor-workbooks/README.md) | devops | ✅ implemented | `devops/monitor-workbooks/` | [Monitor Workbooks overview](https://learn.microsoft.com/en-us/azure/azure-monitor/visualize/workbooks-overview) |
| [Azure Network Watcher](networking/network-watcher/README.md) | networking | ✅ implemented | `networking/network-watcher/` | [Network Watcher overview](https://learn.microsoft.com/en-us/azure/network-watcher/network-watcher-overview) |
| [Azure Policy Exemptions](governance/policy-exemptions/README.md) | governance | ✅ implemented | `governance/policy-exemptions/` | [Policy exemptions](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/exemption-structure) |
| [Azure Cost Management + Budgets](governance/cost-management/README.md) | governance | ✅ implemented | `governance/cost-management/` | [Cost Management overview](https://learn.microsoft.com/en-us/azure/cost-management-billing/cost-management-billing-overview) |
| [Azure Lighthouse (CSP Delegation)](governance/azure-lighthouse/README.md) | governance | ✅ implemented | `governance/azure-lighthouse/` | [Azure Lighthouse overview](https://learn.microsoft.com/en-us/azure/lighthouse/overview) |
| [Azure App Service Autoscale](web/app-service-autoscale/README.md) | web | ✅ implemented | `web/app-service-autoscale/` | [Autoscale in Azure](https://learn.microsoft.com/en-us/azure/azure-monitor/autoscale/autoscale-overview) |
| [Azure Functions Flex Consumption Plan](compute/functions-flex-consumption/README.md) | compute | ✅ implemented | `compute/functions-flex-consumption/` | [Flex Consumption plan](https://learn.microsoft.com/en-us/azure/azure-functions/flex-consumption-plan) |
| [Azure SQL Ledger](database/sql-ledger/README.md) | database | ✅ implemented | `database/sql-ledger/` | [Azure SQL Ledger overview](https://learn.microsoft.com/en-us/azure/azure-sql/database/ledger-overview) |
| [Azure Storage Lifecycle Management](storage/storage-lifecycle-mgmt/README.md) | storage | ✅ implemented | `storage/storage-lifecycle-mgmt/` | [Storage lifecycle management](https://learn.microsoft.com/en-us/azure/storage/blobs/lifecycle-management-overview) |
| [Azure Service Fabric Managed Cluster](compute/service-fabric-managed/README.md) | compute | ✅ implemented | `compute/service-fabric-managed/` | [SF Managed Cluster overview](https://learn.microsoft.com/en-us/azure/service-fabric/overview-managed-cluster) |
| [Azure Orbital Ground Station](industry/azure-orbital/README.md) | industry | ✅ implemented | `industry/azure-orbital/` | [Azure Orbital overview](https://learn.microsoft.com/en-us/azure/orbital/overview) |
| [Azure IoT Hub Device Provisioning Service](industry/iot-hub-dps/README.md) | industry | ✅ implemented | `industry/iot-hub-dps/` | [IoT Hub DPS overview](https://learn.microsoft.com/en-us/azure/iot-dps/about-iot-dps) |
| [Azure Defender for IoT](security/defender-for-iot/README.md) | security | ✅ implemented | `security/defender-for-iot/` | [Defender for IoT overview](https://learn.microsoft.com/en-us/azure/defender-for-iot/organizations/overview) |
| [Azure Managed Identity Federation (Workload Identity)](security/managed-identity-federation/README.md) | security | ✅ implemented | `security/managed-identity-federation/` | [Workload identity federation](https://learn.microsoft.com/en-us/azure/active-directory/workload-identities/workload-identity-federation) |
| [Azure Firewall Premium](networking/firewall-premium/README.md) | networking | ✅ implemented | `networking/firewall-premium/` | [Azure Firewall Premium](https://learn.microsoft.com/en-us/azure/firewall/premium-features) |
| [Azure Private Link Service](networking/private-link-service/README.md) | networking | ✅ implemented | `networking/private-link-service/` | [Private Link Service overview](https://learn.microsoft.com/en-us/azure/private-link/private-link-service-overview) |
| [Azure Application Gateway Ingress Controller (AGIC) on AKS](networking/agic-aks/README.md) | networking | ✅ implemented | `networking/agic-aks/` | [AGIC overview](https://learn.microsoft.com/en-us/azure/application-gateway/ingress-controller-overview) |
| [Azure Image Builder](devops/image-builder/README.md) | devops | ✅ implemented | `devops/image-builder/` | [Azure Image Builder overview](https://learn.microsoft.com/en-us/azure/virtual-machines/image-builder-overview) |
| [Azure Dev Box](devops/azure-dev-box/README.md) | devops | ✅ implemented | `devops/azure-dev-box/` | [Azure Dev Box overview](https://learn.microsoft.com/en-us/azure/dev-box/overview-what-is-microsoft-dev-box) |
| [Azure Deployment Environments](devops/deployment-environments/README.md) | devops | ? implemented | `devops/deployment-environments/` | [Azure Deployment Environments](https://learn.microsoft.com/en-us/azure/deployment-environments/overview-what-is-azure-deployment-environments) |
| [Azure Chaos Studio](devops/chaos-studio/README.md) | devops | ? implemented | `devops/chaos-studio/` | [Azure Chaos Studio](https://learn.microsoft.com/en-us/azure/chaos-studio/chaos-studio-overview) |
| [Azure Lab Services](devops/lab-services/README.md) | devops | ? implemented | `devops/lab-services/` | [Azure Lab Services](https://learn.microsoft.com/en-us/azure/lab-services/lab-services-overview) |
| [Azure Migrate](hybrid/azure-migrate/README.md) | hybrid | ? implemented | `hybrid/azure-migrate/` | [Azure Migrate](https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview) |
| [Azure Advisor + Recommendations](governance/azure-advisor/README.md) | governance | ? implemented | `governance/azure-advisor/` | [Azure Advisor](https://learn.microsoft.com/en-us/azure/advisor/advisor-overview) |
| [Azure Resource Graph](governance/resource-graph/README.md) | governance | ? implemented | `governance/resource-graph/` | [Azure Resource Graph](https://learn.microsoft.com/en-us/azure/governance/resource-graph/overview) |
| [Azure Blueprints](governance/azure-blueprints/README.md) | governance | ? implemented | `governance/azure-blueprints/` | [Azure Blueprints](https://learn.microsoft.com/en-us/azure/governance/blueprints/overview) |
| [Azure Management Groups](governance/management-groups/README.md) | governance | ? implemented | `governance/management-groups/` | [Azure Management Groups](https://learn.microsoft.com/en-us/azure/governance/management-groups/overview) |
| [Azure Arc-enabled Kubernetes](hybrid/arc-kubernetes/README.md) | hybrid | ? implemented | `hybrid/arc-kubernetes/` | [Azure Arc Kubernetes](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/overview) |
| [Azure Arc-enabled SQL Server](hybrid/arc-sql-server/README.md) | hybrid | ? implemented | `hybrid/arc-sql-server/` | [Azure Arc SQL Server](https://learn.microsoft.com/en-us/sql/sql-server/azure-arc/overview) |
| [Azure Site Recovery](disaster-recovery/site-recovery/README.md) | disaster-recovery | ? implemented | `disaster-recovery/site-recovery/` | [Azure Site Recovery](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview) |
| [Azure Backup Vault](disaster-recovery/backup-vault/README.md) | disaster-recovery | ? implemented | `disaster-recovery/backup-vault/` | [Azure Backup Vault](https://learn.microsoft.com/en-us/azure/backup/backup-vault-overview) |
| [Azure VPN Gateway](networking/vpn-gateway/README.md) | networking | ? implemented | `networking/vpn-gateway/` | [Azure VPN Gateway](https://learn.microsoft.com/en-us/azure/vpn-gateway/vpn-gateway-about-vpngateways) |
| [Azure Load Balancer Internal](networking/load-balancer-internal/README.md) | networking | ? implemented | `networking/load-balancer-internal/` | [Azure Load Balancer](https://learn.microsoft.com/en-us/azure/load-balancer/load-balancer-overview) |
| [Azure Application Gateway v2 (WAF)](networking/application-gateway-v2/README.md) | networking | ? implemented | `networking/application-gateway-v2/` | [Application Gateway](https://learn.microsoft.com/en-us/azure/application-gateway/overview) |
| [Azure AI Search](ai-ml/azure-search/README.md) | ai-ml | ? implemented | `ai-ml/azure-search/` | [Azure AI Search](https://learn.microsoft.com/en-us/azure/search/search-what-is-azure-search) |
| [Azure Document Intelligence](ai-ml/azure-form-recognizer/README.md) | ai-ml | ? implemented | `ai-ml/azure-form-recognizer/` | [Document Intelligence](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/overview) |
| [Azure Video Indexer](ai-ml/azure-video-indexer/README.md) | ai-ml | ? implemented | `ai-ml/azure-video-indexer/` | [Azure Video Indexer](https://learn.microsoft.com/en-us/azure/azure-video-indexer/video-indexer-overview) |
| [Azure Key Vault Advanced](security/azure-key-vault-advanced/README.md) | security | ? implemented | `security/azure-key-vault-advanced/` | [Key Vault security](https://learn.microsoft.com/en-us/azure/key-vault/general/security-features) |
| [Azure Synapse Analytics](data/azure-synapse-analytics/README.md) | data | ? implemented | `data/azure-synapse-analytics/` | [Azure Synapse Analytics](https://learn.microsoft.com/en-us/azure/synapse-analytics/overview-what-is) |
| [Azure Databricks](data/azure-databricks/README.md) | data | ? implemented | `data/azure-databricks/` | [Azure Databricks](https://learn.microsoft.com/en-us/azure/databricks/introduction/) |
| [Azure Data Factory](data/azure-data-factory/README.md) | data | ? implemented | `data/azure-data-factory/` | [Azure Data Factory](https://learn.microsoft.com/en-us/azure/data-factory/introduction) |
| [Microsoft Purview](data/azure-purview/README.md) | data | ? implemented | `data/azure-purview/` | [Microsoft Purview](https://learn.microsoft.com/en-us/azure/purview/overview) |
| [Azure HDInsight](data/azure-hdinsight/README.md) | data | ? implemented | `data/azure-hdinsight/` | [Azure HDInsight](https://learn.microsoft.com/en-us/azure/hdinsight/hdinsight-overview) |
| [Azure Stream Analytics](data/stream-analytics/README.md) | data | ? implemented | `data/stream-analytics/` | [Azure Stream Analytics](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-introduction) |
| [Azure Container Instances](compute/azure-container-instances/README.md) | compute | ? implemented | `compute/azure-container-instances/` | [Azure Container Instances](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview) |
| [Azure API Management Developer Portal](web/api-management-developer-portal/README.md) | web | ? implemented | `web/api-management-developer-portal/` | [Azure API Management](https://learn.microsoft.com/en-us/azure/api-management/api-management-key-concepts) |
| [Azure Event Grid](integration/azure-event-grid/README.md) | integration | ? implemented | `integration/azure-event-grid/` | [Azure Event Grid](https://learn.microsoft.com/en-us/azure/event-grid/overview) |
| [Azure Batch](compute/azure-batch/README.md) | compute | ? implemented | `compute/azure-batch/` | [Azure Batch](https://learn.microsoft.com/en-us/azure/batch/batch-technical-overview) |
| [Azure Communication Services](integration/azure-communication-services/README.md) | integration | ? implemented | `integration/azure-communication-services/` | [Azure Communication Services](https://learn.microsoft.com/en-us/azure/communication-services/overview) |
| [Azure CycleCloud](compute/azure-cyclecloud/README.md) | compute | ? implemented | `compute/azure-cyclecloud/` | [Azure CycleCloud](https://learn.microsoft.com/en-us/azure/cyclecloud/overview) |
| [Azure VMSS Autoscale](compute/azure-vmss-autoscale/README.md) | compute | ? implemented | `compute/azure-vmss-autoscale/` | [Azure VMSS](https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/overview) |
| [Azure HPC Cache](compute/azure-hpc-cache/README.md) | compute | ? implemented | `compute/azure-hpc-cache/` | [Azure HPC Cache](https://learn.microsoft.com/en-us/azure/hpc-cache/hpc-cache-overview) |
| [Azure Route Server](networking/azure-route-server/README.md) | networking | ? implemented | `networking/azure-route-server/` | [Azure Route Server](https://learn.microsoft.com/en-us/azure/route-server/overview) |
| [Azure Virtual Network Manager](networking/azure-virtual-network-manager/README.md) | networking | ? implemented | `networking/azure-virtual-network-manager/` | [Azure VNet Manager](https://learn.microsoft.com/en-us/azure/virtual-network-manager/overview) |
| [Azure Private DNS Resolver](networking/azure-private-dns-resolver/README.md) | networking | ✅ implemented | `networking/azure-private-dns-resolver/` | [Azure Private DNS Resolver](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview) |
| [Azure Firewall Manager](networking/azure-firewall-manager/README.md) | networking | ✅ implemented | `networking/azure-firewall-manager/` | [Azure Firewall Manager](https://learn.microsoft.com/en-us/azure/firewall-manager/overview) |
| [Azure DDoS IP Protection](security/azure-ddos-ip-protection/README.md) | security | ✅ implemented | `security/azure-ddos-ip-protection/` | [Azure DDoS Protection](https://learn.microsoft.com/en-us/azure/ddos-protection/ddos-protection-overview) |
| [Microsoft Defender for Cloud](security/microsoft-defender-for-cloud/README.md) | security | ✅ implemented | `security/microsoft-defender-for-cloud/` | [Defender for Cloud](https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-cloud-introduction) |
| [Azure Attestation](security/azure-attestation/README.md) | security | ✅ implemented | `security/azure-attestation/` | [Azure Attestation](https://learn.microsoft.com/en-us/azure/attestation/overview) |
| [Azure SQL Managed Instance Auto-failover](database/azure-sql-managed-instance-auto/README.md) | database | ✅ implemented | `database/azure-sql-managed-instance-auto/` | [Azure SQL MI](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/sql-managed-instance-paas-overview) |
| [Azure CosmosDB Cassandra API](database/azure-cosmosdb-cassandra/README.md) | database | ✅ implemented | `database/azure-cosmosdb-cassandra/` | [Cosmos DB Cassandra](https://learn.microsoft.com/en-us/azure/cosmos-db/cassandra/introduction) |
| [Azure PostgreSQL Geo-Redundant](database/azure-postgresql-geo-redundant/README.md) | database | ✅ implemented | `database/azure-postgresql-geo-redundant/` | [PostgreSQL Flexible Server](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/overview) |
| [Azure File Sync](storage/azure-file-sync/README.md) | storage | ✅ implemented | `storage/azure-file-sync/` | [Azure File Sync](https://learn.microsoft.com/en-us/azure/storage/file-sync/file-sync-introduction) |
| [Azure Storage Account Secure](storage/azure-storage-account-secure/README.md) | storage | ✅ implemented | `storage/azure-storage-account-secure/` | [Storage security guide](https://learn.microsoft.com/en-us/azure/storage/blobs/security-recommendations) |
| [Azure Backup for Blobs](storage/azure-backup-blobs/README.md) | storage | ✅ implemented | `storage/azure-backup-blobs/` | [Azure Backup for Blobs](https://learn.microsoft.com/en-us/azure/backup/blob-backup-overview) |
| [Azure Static Web Apps + API](web/azure-static-web-apps-api/README.md) | web | ✅ implemented | `web/azure-static-web-apps-api/` | [Azure Static Web Apps](https://learn.microsoft.com/en-us/azure/static-web-apps/overview) |
| [Azure App Service Environment](web/azure-app-service-environment/README.md) | web | ✅ implemented | `web/azure-app-service-environment/` | [ASEv3 overview](https://learn.microsoft.com/en-us/azure/app-service/environment/intro) |
| [Azure Front Door CDN](web/azure-front-door-cdn/README.md) | web | ✅ implemented | `web/azure-front-door-cdn/` | [Azure Front Door](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-overview) |
| [Azure Logic Apps Consumption](integration/azure-logic-apps-consumption/README.md) | integration | ✅ implemented | `integration/azure-logic-apps-consumption/` | [Logic Apps Consumption](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-pricing) |
| [Azure Service Bus Geo-DR](integration/azure-service-bus-geo-dr/README.md) | integration | ✅ implemented | `integration/azure-service-bus-geo-dr/` | [Service Bus Geo-DR](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-geo-dr) |
| [Azure Notification Hubs](integration/azure-notification-hubs/README.md) | integration | ✅ implemented | `integration/azure-notification-hubs/` | [Azure Notification Hubs](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview) |
| [Azure Applied AI Services](ai-ml/azure-applied-ai-services/README.md) | ai-ml | ✅ implemented | `ai-ml/azure-applied-ai-services/` | [Azure Applied AI Services](https://learn.microsoft.com/en-us/azure/applied-ai-services/) |
| [Azure OpenAI Embeddings](ai-ml/azure-openai-embeddings/README.md) | ai-ml | ✅ implemented | `ai-ml/azure-openai-embeddings/` | [Azure OpenAI Embeddings](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/understand-embeddings) |
| [Azure Machine Learning Studio](ai-ml/azure-machine-learning-studio/README.md) | ai-ml | ✅ implemented | `ai-ml/azure-machine-learning-studio/` | [Azure Machine Learning](https://learn.microsoft.com/en-us/azure/machine-learning/overview-what-is-azure-machine-learning) |
| [Azure Monitor Logs](devops/azure-monitor-logs/README.md) | devops | ✅ implemented | `devops/azure-monitor-logs/` | [Azure Monitor Logs](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/log-analytics-overview) |
| [Azure Dashboard](devops/azure-dashboard/README.md) | devops | ✅ implemented | `devops/azure-dashboard/` | [Azure Dashboards](https://learn.microsoft.com/en-us/azure/azure-portal/azure-portal-dashboards) |
| [Azure Load Testing](devops/azure-load-testing-new/README.md) | devops | ✅ implemented | `devops/azure-load-testing-new/` | [Azure Load Testing](https://learn.microsoft.com/en-us/azure/load-testing/overview-what-is-azure-load-testing) |
| [Azure Policy Initiatives](governance/azure-policy-initiatives/README.md) | governance | ✅ implemented | `governance/azure-policy-initiatives/` | [Azure Policy Initiatives](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/initiative-definition-structure) |
| [Azure Tags Governance](governance/azure-tags-governance/README.md) | governance | ✅ implemented | `governance/azure-tags-governance/` | [Azure Tagging strategy](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-tagging) |
| [Azure Managed Grafana](devops/azure-managed-grafana/README.md) | devops | ✅ implemented | `devops/azure-managed-grafana/` | [Azure Managed Grafana](https://learn.microsoft.com/en-us/azure/managed-grafana/overview) |
| [Azure Data Explorer](data/azure-data-explorer/README.md) | data | ✅ implemented | `data/azure-data-explorer/` | [Azure Data Explorer](https://learn.microsoft.com/en-us/azure/data-explorer/data-explorer-overview) |
| [Azure Digital Twins](compute/azure-digital-twins/README.md) | compute | ✅ implemented | `compute/azure-digital-twins/` | [Azure Digital Twins](https://learn.microsoft.com/en-us/azure/digital-twins/overview) |
| [Azure Spring Apps](compute/azure-spring-apps/README.md) | compute | ✅ implemented | `compute/azure-spring-apps/` | [Azure Spring Apps](https://learn.microsoft.com/en-us/azure/spring-apps/basic-standard/overview) |
| [Azure Container Apps Jobs](compute/azure-container-apps-jobs/README.md) | compute | ✅ implemented | `compute/azure-container-apps-jobs/` | [Container Apps Jobs](https://learn.microsoft.com/en-us/azure/container-apps/jobs) · [Atlas-to-Fabric mirroring](compute/azure-container-apps-jobs/examples/atlas-mirror/README.md) |
| [Azure Kubernetes Fleet Manager](compute/azure-kubernetes-fleet/README.md) | compute | ✅ implemented | `compute/azure-kubernetes-fleet/` | [AKS Fleet Manager](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/overview) |
| [Azure Confidential Computing (SGX VMs)](security/azure-confidential-computing/README.md) | security | ✅ implemented | `security/azure-confidential-computing/` | [Confidential Computing](https://learn.microsoft.com/en-us/azure/confidential-computing/overview) |
| [Azure Red Hat OpenShift (ARO)](compute/azure-red-hat-openshift/README.md) | compute | ✅ implemented | `compute/azure-red-hat-openshift/` | [ARO](https://learn.microsoft.com/en-us/azure/openshift/intro-openshift) |
| [Azure VMware Solution (AVS)](hybrid/azure-vmware-solution/README.md) | hybrid | ✅ implemented | `hybrid/azure-vmware-solution/` | [AVS](https://learn.microsoft.com/en-us/azure/azure-vmware/introduction) |
| [Azure Arc-enabled Data Services](hybrid/arc-data-services/README.md) | hybrid | ✅ implemented | `hybrid/arc-data-services/` | [Arc Data Services](https://learn.microsoft.com/en-us/azure/azure-arc/data/overview) |
| [Microsoft Entra External ID (B2C)](security/entra-external-id/README.md) | security | ✅ implemented | `security/entra-external-id/` | [Entra External ID](https://learn.microsoft.com/en-us/azure/active-directory-b2c/overview) |
| [Azure AI Foundry](ai-ml/azure-ai-foundry/README.md) | ai-ml | ✅ implemented | `ai-ml/azure-ai-foundry/` | [AI Foundry](https://learn.microsoft.com/en-us/azure/ai-studio/what-is-ai-studio) |
| [Azure Container Storage](storage/azure-container-storage/README.md) | storage | ✅ implemented | `storage/azure-container-storage/` | [Container Storage](https://learn.microsoft.com/en-us/azure/storage/container-storage/container-storage-introduction) |
| [Azure Elastic SAN](storage/azure-elastic-san/README.md) | storage | ✅ implemented | `storage/azure-elastic-san/` | [Elastic SAN](https://learn.microsoft.com/en-us/azure/storage/elastic-san/elastic-san-introduction) |
| [Azure Payment HSM](security/azure-payment-hsm/README.md) | security | ✅ implemented | `security/azure-payment-hsm/` | [Payment HSM](https://learn.microsoft.com/en-us/azure/payment-hsm/overview) |
| [Azure Backup for VMs](disaster-recovery/backup-vms/README.md) | disaster-recovery | ✅ implemented | `disaster-recovery/backup-vms/` | [VM Backup](https://learn.microsoft.com/en-us/azure/backup/backup-azure-vms-introduction) |
| [Azure Site Recovery for AVS](disaster-recovery/site-recovery-avs/README.md) | disaster-recovery | ✅ implemented | `disaster-recovery/site-recovery-avs/` | [ASR for AVS](https://learn.microsoft.com/en-us/azure/site-recovery/avs-tutorial-prepare-azure) |
| [Multi-region Active-Active](reliability/multi-region-active-active/README.md) | reliability | ✅ implemented | `reliability/multi-region-active-active/` | [Multi-region AA](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/multi-region) |
| [Availability Zones Pattern](reliability/availability-zones/README.md) | reliability | ✅ implemented | `reliability/availability-zones/` | [Availability Zones](https://learn.microsoft.com/en-us/azure/reliability/availability-zones-overview) |
| [Azure Operator Nexus](industry/azure-operator-nexus/README.md) | industry | ✅ implemented | `industry/azure-operator-nexus/` | [Operator Nexus](https://learn.microsoft.com/en-us/azure/operator-nexus/overview) |
| [Azure CycleCloud + Slurm](hpc/cyclecloud-slurm/README.md) | hpc | ✅ implemented | `hpc/cyclecloud-slurm/` | [CycleCloud](https://learn.microsoft.com/en-us/azure/cyclecloud/overview) |
| [Azure Well-Architected Governance](governance/waf-governance/README.md) | governance | ✅ implemented | `governance/waf-governance/` | [WAF](https://learn.microsoft.com/en-us/azure/well-architected/) |
| [Azure Sovereign Landing Zone](governance/sovereign-landing-zone/README.md) | governance | ✅ implemented | `governance/sovereign-landing-zone/` | [Sovereign LZ](https://learn.microsoft.com/en-us/azure/governance/landing-zones/sovereign-landing-zone-overview) |
| [Multi-region APIM + Event Grid Fanout](integration/apim-event-grid-fanout/README.md) | integration | ✅ implemented | `integration/apim-event-grid-fanout/` | [APIM + Event Grid](https://learn.microsoft.com/en-us/azure/api-management/api-management-event-grid-integration) |
| [Azure API Management Internal VNet](networking/apim-internal-vnet/README.md) | networking | ✅ implemented | `networking/apim-internal-vnet/` | [APIM Internal VNet](https://learn.microsoft.com/en-us/azure/api-management/api-management-using-with-internal-vnet) |
| [Azure Private Endpoint Hub (#250)](networking/private-endpoint-hub/README.md) | networking | ✅ implemented | `networking/private-endpoint-hub/` | [Private Link Hub](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) |
| [Azure Monitor SIEM (Sentinel)](security/azure-sentinel/README.md) | security | ✅ implemented | `security/azure-sentinel/` | [Sentinel](https://learn.microsoft.com/en-us/azure/sentinel/overview) |
| [Azure Defender for Containers](security/defender-for-containers/README.md) | security | ✅ implemented | `security/defender-for-containers/` | [Defender Containers](https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-containers-introduction) |
| [Azure Container Registry Tasks](devops/acr-tasks/README.md) | devops | ✅ implemented | `devops/acr-tasks/` | [ACR Tasks](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-tasks-overview) |
| [Azure DevTest Labs](devops/devtest-labs/README.md) | devops | ✅ implemented | `devops/devtest-labs/` | [DevTest Labs](https://learn.microsoft.com/en-us/azure/devtest-labs/devtest-lab-overview) |
| [Azure Managed Disks ZRS](storage/managed-disks-zrs/README.md) | storage | ✅ implemented | `storage/managed-disks-zrs/` | [Managed Disks ZRS](https://learn.microsoft.com/en-us/azure/virtual-machines/disks-redundancy) |
| [Azure NetApp Files Cross-Region](storage/netapp-cross-region/README.md) | storage | ✅ implemented | `storage/netapp-cross-region/` | [ANF CRR](https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-introduction) |
| [Azure Database for MySQL HA](database/mysql-flexible-ha/README.md) | database | ✅ implemented | `database/mysql-flexible-ha/` | [MySQL Flexible HA](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/concepts-high-availability) |
| [Azure SQL Hyperscale](database/sql-hyperscale/README.md) | database | ✅ implemented | `database/sql-hyperscale/` | [SQL Hyperscale](https://learn.microsoft.com/en-us/azure/azure-sql/database/service-tier-hyperscale-frequently-asked-questions-faq) |
| [Azure Cosmos DB for MongoDB](database/cosmos-mongodb/README.md) | database | ✅ implemented | `database/cosmos-mongodb/` | [Cosmos MongoDB](https://learn.microsoft.com/en-us/azure/cosmos-db/mongodb/introduction) |
| [Azure Synapse Link for Cosmos DB](data/synapse-link-cosmos/README.md) | data | ✅ implemented | `data/synapse-link-cosmos/` | [Synapse Link](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link) |
| [Real-time Analytics with Microsoft Fabric](data/fabric-real-time-analytics/README.md) | data | ✅ implemented | `data/fabric-real-time-analytics/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [ETL/ELT with Azure Data Factory + Synapse](data/etl-data-factory-synapse/README.md) | data | ✅ implemented | `data/etl-data-factory-synapse/` | [ETL/ELT guide](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl) |
| [Modern Analytics with Azure Databricks](data/databricks-modern-analytics/README.md) | data | ✅ implemented | `data/databricks-modern-analytics/` | [Databricks Modern Analytics](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture) |
| [Mission-Critical Baseline (Web Tier)](reliability/mission-critical-web/README.md) | reliability | ✅ implemented | `reliability/mission-critical-web/` | [Mission-Critical AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro) |
| [Deployment Stamps Pattern](reliability/deployment-stamps/README.md) | reliability | ✅ implemented | `reliability/deployment-stamps/` | [Deployment Stamps](https://learn.microsoft.com/en-us/azure/architecture/patterns/deployment-stamp) |
| [DR for Azure SQL with Auto-Failover Groups](disaster-recovery/sql-auto-failover/README.md) | disaster-recovery | ✅ implemented | `disaster-recovery/sql-auto-failover/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Cross-Region AKS Disaster Recovery](disaster-recovery/aks-cross-region/README.md) | disaster-recovery | ✅ implemented | `disaster-recovery/aks-cross-region/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Zero Trust Network Access](security/zero-trust-access/README.md) | security | ✅ implemented | `security/zero-trust-access/` | [Zero Trust security](https://learn.microsoft.com/en-us/azure/architecture/guide/security/security-start-here) |
| [Privileged Identity Management (PIM)](security/pim/README.md) | security | ✅ implemented | `security/pim/` | [PIM documentation](https://learn.microsoft.com/en-us/azure/active-directory/privileged-identity-management/pim-configure) |
| [Azure Backup for VMs (Policy-Driven)](disaster-recovery/backup-policy-vms/README.md) | disaster-recovery | Terraform and Bicep | `disaster-recovery/backup-policy-vms/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Azure SQL Database Security Module](database/sql-database-security-module/README.md) | database | Terraform and Bicep | `database/sql-database-security-module/` | [Azure SQL Database security](https://learn.microsoft.com/en-us/azure/azure-sql/database/security-overview) |
| [Document Intelligence Ingestion Pipeline](ai-ml/document-intelligence-pipeline/README.md) | ai-ml | Terraform and Bicep | `ai-ml/document-intelligence-pipeline/` | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [ExpressRoute and VPN Coexistence](networking/expressroute-vpn-coexist/README.md) | networking | Terraform and Bicep | `networking/expressroute-vpn-coexist/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/expressroute-vpn-failover) |
| [Health Endpoint Monitoring](reliability/health-endpoint-monitoring/README.md) | reliability | Terraform and Bicep | `reliability/health-endpoint-monitoring/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring) |
| [Network Security Module](networking/network-security-module/README.md) | networking | Terraform and Bicep | `networking/network-security-module/` | [Custom repository module](networking/network-security-module/assessment/CAF_ASSESSMENT.md) |
| [Azure Virtual WAN Hub-Spoke](networking/virtual-wan/README.md) | networking | Terraform and Bicep | `networking/virtual-wan/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke-virtual-wan-architecture) |
| [IPv6 Hub-Spoke Network Topology](networking/ipv6-dual-stack/README.md) | networking | Terraform and Bicep | `networking/ipv6-dual-stack/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/ipv6-architecture) |
| [WordPress on App Service](web/wordpress-app-service/README.md) | web | Terraform and Bicep | `web/wordpress-app-service/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-app-service) |
| [Event-driven Redis cache updates from Cosmos DB](database/event-driven-redis-cosmos/README.md) | database | Terraform and Bicep | `database/event-driven-redis-cosmos/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/event-driven-cache-updates-azure-managed-redis-cosmos-db) |
| [WordPress on Azure Kubernetes Service](web/wordpress-aks/README.md) | web | Terraform and Bicep | `web/wordpress-aks/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-container) |
| [Basic Microsoft Foundry hosted chat](ai-ml/basic-foundry-chat/README.md) | ai-ml | Terraform and Bicep | `ai-ml/basic-foundry-chat/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/basic-microsoft-foundry-chat) |
| [Azure Quantum integration with a classical application](compute/quantum-classical-integration/README.md) | compute | Terraform and Bicep | `compute/quantum-classical-integration/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/quantum/quantum-computing-integration-with-classical-apps) |
| [Cache-aside with Azure Managed Redis and PostgreSQL](database/cache-aside-redis-postgresql/README.md) | database | Terraform and Bicep | `database/cache-aside-redis-postgresql/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/cache-aside-azure-managed-redis-postgresql) |
| [Azure Sandbox](governance/azure-sandbox/README.md) | governance | Terraform and Bicep | `governance/azure-sandbox/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/guide/azure-sandbox/azure-sandbox) |
| [Write-through caching with Azure SQL Database and Azure Managed Redis](database/write-through-redis-sql/README.md) | database | Terraform and Bicep | `database/write-through-redis-sql/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/write-through-caching-azure-sql-managed-redis) |
| [Moodle on Azure NetApp Files](web/moodle-netapp-files/README.md) | web | Terraform and Bicep | `web/moodle-netapp-files/` | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/moodle-azure-netapp-files) |

## Per-Solution Documentation Standard

Each solution folder should contain:

- `README.md` with:
  - title
  - summary
  - original source link
  - category
  - implementation status
  - architecture overview
  - deployed resources
  - prerequisites
  - usage steps
  - customization guidance
  - operational considerations
  - cost considerations
  - security considerations
  - known gaps
  - next steps
- `ARCHITECTURE.md` for detailed design notes and diagrams
- implementation files such as Terraform, Bicep, scripts, examples, and test assets

## Tracking Workflow

1. Add or update an entry in `catalog/azure-architecture-catalog.yaml`
2. Create the category and solution folder if it does not exist (e.g., `integration/solution-name/`)
3. Add a detailed `README.md` with the source URL and implementation notes
4. Add or update implementation assets
5. Update this root index table

## Notes

- Repository uses a flat category structure: `<category>/<solution-slug>/`
- Event Hubs implementation relocated to `integration/` category for consistency
