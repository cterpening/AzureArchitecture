# Azure Architecture Starters

Explore 279 Azure infrastructure starters in Terraform and Bicep. The collection includes implementations of Microsoft Azure Architecture Center scenarios and examples developed for this project.

[Browse the starter index](#current-index) · [Search the website directory](https://cterpening.github.io/azure-architecture-starter-site/starters.html) · [Explore the architecture roadmap](https://cterpening.github.io/azure-architecture-starter-site/#roadmap)

## Use a starter

Open a starter’s README to see what it provisions, which inputs you need, and how to test and deploy it. Choose one implementation for your deployment.

| Implementation | Folder |
| --- | --- |
| Terraform | `terraform/` |
| Bicep | `bicep/` |
| Terraform with Azure Verified Modules | `AVM_Terraform/`, where available |
| Bicep with Azure Verified Modules | `AVM_Bicep/`, where available |

For Terraform, run `terraform init` and `terraform plan` from the folder you choose. For Bicep, use the deployment scope and parameters in the starter README. The hub-and-spoke networking guide compares all four implementations and shows how to turn off the optional firewall for a lab. [Hub-and-spoke guide](networking/hub-spoke-topology/README.md#choose-a-starter)

### Existing Terraform deployments

If you previously ran Terraform from the starter’s top-level folder, back up your state before switching to `terraform/`. Keep the dependency lock file and variable files with the configuration. Update pipeline working directories, variable-file paths, and any module sources that point to the old folder.

- **Remote state.** Initialize the new directory with the original backend and state key, then select the original workspace.
- **Local state.** For the default backend, move `terraform.tfstate`, its backup, and any `terraform.tfstate.d/` workspace directory together. For a custom local backend, check how its state path resolves from the new directory.

Run `terraform state list` to confirm you can see your existing resources. Review `terraform plan` before applying changes. [AzureRM provider upgrade guide](catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Coverage and validation

| Question | Where to look |
| --- | --- |
| What does each starter cost per day, month and year? | [Cost comparison](catalog/cost-estimates.md) · [Excel](catalog/cost-estimates.xlsx) · [CSV](catalog/cost-estimates.csv) |
| How do I fill gaps or price a different workload size? | [Missing inputs by case](catalog/cost-blockers.md) / [S, M, L and XL estimates](catalog/cost-scenarios.csv) / [Sizing and network traffic](scripts/cost-estimates/SIZING.md) / [Private charges](scripts/cost-estimates/SUPPLEMENTAL.md) |
| Which Microsoft architectures have a starter, and what’s missing? | [Architecture Center coverage](catalog/architecture-center-coverage.md) |
| What implementation work is still on the public roadmap? | [Open roadmap items and their next steps](https://cterpening.github.io/azure-architecture-starter-site/?coverage=open#roadmap) |
| Can I try a CAF fix on one resource group? | [Audit missing tags, optionally enforce inheritance, and choose when to backfill](governance/azure-policy-initiatives/README.md#optional-caf-tag-inheritance) |
| Which starters use Azure Verified Modules, and which versions were tested? | [Module assessment by starter](catalog/avm-assessment.md#starter-lookup) |
| Which Azure OpenAI models do the starters use, and when do they retire? | [Model versions and suggested replacements](ai-ml/MODEL_INVENTORY.md) |
| What passed locally, and how can I repeat the checks? | [Repository audit](catalog/repository-audit.md#local-checks) |
| Where can I find the catalog data? | [Starter catalog (YAML)](catalog/azure-architecture-catalog.yaml) · [Microsoft Learn inventory (JSON)](catalog/architecture-center-inventory.json) |

To add or refresh a starter, use the [contributing guide](CONTRIBUTING.md) and [validation checklist](STARTER_VALIDATION.md). Open work is tracked in the [backlog](BACKLOG.md).

## Current Index

Choose a category or a starter title. Each title opens the starter README. Some historical titles share an implementation.

[AI and machine learning](#ai-and-machine-learning) · [Compute](#compute) · [Data and analytics](#data-and-analytics) · [Databases](#databases) · [DevOps](#devops) · [Disaster recovery](#disaster-recovery) · [Governance](#governance) · [High-performance computing](#high-performance-computing) · [Hybrid cloud](#hybrid-cloud) · [Industry solutions](#industry-solutions) · [Integration](#integration) · [Networking](#networking) · [Reliability](#reliability) · [Security](#security) · [Storage](#storage) · [Web](#web)

### AI and machine learning

| Starter | Source |
| --- | --- |
| [AKS with Azure AI Foundry — GenAI Workloads on Kubernetes](ai-ml/aks-azure-ai-foundry/README.md) | [Azure OpenAI chat baseline landing zone](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone) |
| [Azure AI Content Safety](ai-ml/ai-content-safety/README.md) | [AI Content Safety overview](https://learn.microsoft.com/en-us/azure/ai-services/content-safety/overview) |
| [Azure AI Document Intelligence](ai-ml/ai-document-intelligence/README.md) | [Azure AI Document Intelligence](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/) |
| [Azure AI Foundry](ai-ml/azure-ai-foundry/README.md) | [AI Foundry](https://learn.microsoft.com/en-us/azure/ai-studio/what-is-ai-studio) |
| [Azure AI Foundry Agent Service Baseline](ai-ml/azure-ai-foundry-agent-baseline/README.md) | [Azure AI Foundry Agent Service Baseline](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone) |
| [Azure AI Foundry RAG with Azure AI Search](ai-ml/azure-ai-foundry-rag/README.md) | [RAG solution design guide](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/rag-solution-design-and-evaluation-guide) |
| [Azure AI Search](ai-ml/azure-search/README.md) | [Azure AI Search](https://learn.microsoft.com/en-us/azure/search/search-what-is-azure-search) |
| [Azure AI Search (Semantic)](ai-ml/ai-search-semantic/README.md) | [Azure AI Search Semantic ranking](https://learn.microsoft.com/en-us/azure/search/semantic-search-overview) |
| [Azure AI Search Semantic + Vector RAG](ai-ml/ai-search-vector-rag/README.md) | [RAG with Azure AI Search](https://learn.microsoft.com/en-us/azure/search/retrieval-augmented-generation-overview) |
| [Azure AI Search with Semantic Ranking](ai-ml/ai-search-semantic/README.md) | [RAG solution design guide](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/rag/rag-solution-design-and-evaluation-guide) |
| [Azure Applied AI Services](ai-ml/azure-applied-ai-services/README.md) | [Azure Applied AI Services](https://learn.microsoft.com/en-us/azure/applied-ai-services/) |
| [Azure Bot Service](ai-ml/azure-bot-service/README.md) | [Azure Bot Service overview](https://learn.microsoft.com/en-us/azure/bot-service/bot-service-overview) |
| [Azure Cognitive Services Multi-Service](ai-ml/cognitive-services/README.md) | [Azure AI services overview](https://learn.microsoft.com/en-us/azure/ai-services/what-are-ai-services) |
| [Azure Document Intelligence](ai-ml/azure-form-recognizer/README.md) | [Document Intelligence](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/overview) |
| [Azure Machine Learning Batch Inference Pipeline](ai-ml/aml-batch-inference/README.md) | [AML batch endpoints](https://learn.microsoft.com/en-us/azure/machine-learning/concept-endpoints-batch) |
| [Azure Machine Learning Studio](ai-ml/azure-machine-learning-studio/README.md) | [Azure Machine Learning](https://learn.microsoft.com/en-us/azure/machine-learning/overview-what-is-azure-machine-learning) |
| [Azure OpenAI Assistants API](ai-ml/openai-assistants/README.md) | [Azure OpenAI Assistants](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/assistants) |
| [Azure OpenAI Batch API](ai-ml/openai-batch/README.md) | [Azure OpenAI Batch](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/batch) |
| [Azure OpenAI Chat Baseline](ai-ml/azure-openai-chat-baseline/README.md) | [Azure OpenAI chat baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-openai-e2e-chat) |
| [Azure OpenAI Embeddings](ai-ml/azure-openai-embeddings/README.md) | [Azure OpenAI Embeddings](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/understand-embeddings) |
| [Azure OpenAI with APIM Token Throttling](ai-ml/openai-apim-gateway/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) · [Verified monitoring workflow](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-monitoring) |
| [Azure Video Indexer](ai-ml/azure-video-indexer/README.md) | [Azure Video Indexer](https://learn.microsoft.com/en-us/azure/azure-video-indexer/video-indexer-overview) |
| [Basic Microsoft Foundry hosted chat](ai-ml/basic-foundry-chat/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/basic-microsoft-foundry-chat) |
| [Document Intelligence Ingestion Pipeline](ai-ml/document-intelligence-pipeline/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [LLM Fine-Tuning on Azure AI Foundry](ai-ml/ai-foundry-llm-fine-tuning/README.md) | [Fine-tune models in AI Foundry](https://learn.microsoft.com/en-us/azure/ai-studio/concepts/fine-tuning-overview) |
| [MLOps v2 on Azure](ai-ml/mlops-v2/README.md) | [Machine learning operations (MLOps) v2](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/machine-learning-operations-v2) |
| [Multi-Modal AI — Vision + Language](ai-ml/multimodal-vision-language/README.md) | [Using vision-enabled chat models](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/gpt-with-vision) |
| [Responsible AI Dashboard Infrastructure](ai-ml/responsible-ai-dashboard/README.md) | [Responsible AI dashboard overview](https://learn.microsoft.com/en-us/azure/machine-learning/concept-responsible-ai-dashboard) |
| [Responsible AI Governance Dashboard](ai-ml/responsible-ai-dashboard/README.md) | [RAI dashboard overview](https://learn.microsoft.com/en-us/azure/machine-learning/concept-responsible-ai-dashboard) |

### Compute

| Starter | Source |
| --- | --- |
| [AKS Microservices with Istio Service Mesh](compute/aks-microservices-service-mesh/README.md) | [Microservices on AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices) |
| [AKS Secure Baseline for PCI-DSS](compute/aks-secure-baseline-pci/README.md) | [AKS regulated cluster for PCI-DSS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-pci/aks-pci-intro) |
| [AKS Workload Identity](compute/aks-workload-identity/README.md) | [AKS Workload Identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview) |
| [Azure Batch](compute/azure-batch/README.md) | [Azure Batch](https://learn.microsoft.com/en-us/azure/batch/batch-technical-overview) |
| [Azure Batch HPC Rendering Farm](compute/azure-batch-rendering/README.md) | [Azure Batch overview](https://learn.microsoft.com/en-us/azure/batch/batch-technical-overview) |
| [Azure Container Apps Jobs](compute/container-apps-jobs/README.md) | [Container Apps Jobs](https://learn.microsoft.com/en-us/azure/container-apps/jobs) |
| [Azure Container Apps Jobs](compute/azure-container-apps-jobs/README.md) | [Container Apps Jobs](https://learn.microsoft.com/en-us/azure/container-apps/jobs) · [Atlas-to-Fabric mirroring](compute/azure-container-apps-jobs/examples/atlas-mirror/README.md) |
| [Azure Container Apps Microservices](compute/container-apps-microservices/README.md) | [Microservices with Container Apps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps) |
| [Azure Container Apps with Dapr](compute/container-apps-dapr/README.md) | [Container Apps Dapr overview](https://learn.microsoft.com/en-us/azure/container-apps/dapr-overview) |
| [Azure Container Instances](compute/container-instances/README.md) | [ACI overview](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview) |
| [Azure Container Instances](compute/azure-container-instances/README.md) | [Azure Container Instances](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview) |
| [Azure CycleCloud](compute/azure-cyclecloud/README.md) | [Azure CycleCloud](https://learn.microsoft.com/en-us/azure/cyclecloud/overview) |
| [Azure Digital Twins](compute/azure-digital-twins/README.md) | [Azure Digital Twins](https://learn.microsoft.com/en-us/azure/digital-twins/overview) |
| [Azure Functions Durable (Fan-out/Fan-in)](compute/functions-durable/README.md) | [Durable Functions fan-out/fan-in](https://learn.microsoft.com/en-us/azure/azure-functions/durable/durable-functions-cloud-backup) |
| [Azure Functions Flex Consumption Plan](compute/functions-flex-consumption/README.md) | [Flex Consumption plan](https://learn.microsoft.com/en-us/azure/azure-functions/flex-consumption-plan) |
| [Azure Functions Premium — Event-Driven](compute/functions-premium-event-driven/README.md) | [Functions Premium plan](https://learn.microsoft.com/en-us/azure/azure-functions/functions-premium-plan) |
| [Azure HPC Cache](compute/azure-hpc-cache/README.md) | [Azure HPC Cache](https://learn.microsoft.com/en-us/azure/hpc-cache/hpc-cache-overview) |
| [Azure Kubernetes Fleet Manager](compute/aks-fleet-manager/README.md) | [AKS Fleet Manager overview](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/overview) |
| [Azure Kubernetes Fleet Manager](compute/azure-kubernetes-fleet/README.md) | [AKS Fleet Manager](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/overview) |
| [Azure Kubernetes Service (AKS) Baseline Architecture](compute/aks-baseline/README.md) | [Baseline architecture for an AKS cluster](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks) |
| [Azure Kubernetes Service with KEDA](compute/aks-keda-autoscaling/README.md) | [KEDA on AKS](https://learn.microsoft.com/en-us/azure/aks/keda-about) |
| [Azure Quantum integration with a classical application](compute/quantum-classical-integration/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/quantum/quantum-computing-integration-with-classical-apps) |
| [Azure Red Hat OpenShift](compute/azure-red-hat-openshift/README.md) | [ARO reference architecture](https://learn.microsoft.com/en-us/azure/openshift/intro-openshift) |
| [Azure Red Hat OpenShift (ARO)](compute/azure-red-hat-openshift/README.md) | [ARO](https://learn.microsoft.com/en-us/azure/openshift/intro-openshift) |
| [Azure Service Fabric Managed Cluster](compute/service-fabric-managed/README.md) | [SF Managed Cluster overview](https://learn.microsoft.com/en-us/azure/service-fabric/overview-managed-cluster) |
| [Azure Service Fabric Stateful Microservices](compute/service-fabric-stateful/README.md) | [Service Fabric overview](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-overview) |
| [Azure Spring Apps](compute/azure-spring-apps/README.md) | [Azure Spring Apps](https://learn.microsoft.com/en-us/azure/spring-apps/basic-standard/overview) |
| [Azure Spring Apps Enterprise (retiring in 2028)](compute/azure-spring-apps/README.md) | [Azure Spring Apps docs](https://learn.microsoft.com/en-us/azure/spring-apps/) |
| [Azure Spring Apps Standard (v2)](compute/azure-spring-apps-v2/README.md) | [Azure Spring Apps overview](https://learn.microsoft.com/en-us/azure/spring-apps/overview) |
| [Azure Virtual Desktop Enterprise](compute/azure-virtual-desktop/README.md) | [AVD for the enterprise](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/wvd/windows-virtual-desktop) |
| [Azure VMSS Autoscale](compute/azure-vmss-autoscale/README.md) | [Azure VMSS](https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/overview) |
| [Batch Processing with Azure Batch](compute/batch-processing-azure-batch/README.md) | [Azure Batch overview](https://learn.microsoft.com/en-us/azure/batch/batch-technical-overview) |
| [Microservices with Dapr on AKS](compute/aks-dapr-microservices/README.md) | [Advanced AKS microservices architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices-advanced) |

### Data and analytics

| Starter | Source |
| --- | --- |
| [Azure Cache for Redis](data/azure-cache-redis/README.md) | [Caching guidance on Azure](https://learn.microsoft.com/en-us/azure/architecture/best-practices/caching) |
| [Azure Cosmos DB for NoSQL (Serverless)](data/cosmos-db-serverless/README.md) | [Azure Cosmos DB serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless) |
| [Azure Cosmos DB Multi-Region Write](data/cosmos-db-multi-region/README.md) | [Globally distributed apps with Cosmos DB](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/globally-distributed-mission-critical-applications-using-cosmos-db) |
| [Azure Cosmos DB Synapse Link](data/cosmos-db-synapse-link/README.md) | [Cosmos DB Synapse Link](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link) |
| [Azure Data Explorer](data/azure-data-explorer/README.md) | [Azure Data Explorer](https://learn.microsoft.com/en-us/azure/data-explorer/data-explorer-overview) |
| [Azure Data Explorer (Kusto) Analytics](data/azure-data-explorer/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Azure Data Factory](data/azure-data-factory/README.md) | [Azure Data Factory](https://learn.microsoft.com/en-us/azure/data-factory/introduction) |
| [Azure Data Factory ETL Pipeline](data/data-factory-etl/README.md) | [ETL on Azure](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl) |
| [Azure Databricks](data/azure-databricks/README.md) | [Azure Databricks](https://learn.microsoft.com/en-us/azure/databricks/introduction/) |
| [Azure Databricks Delta Lake](data/databricks-delta-lake/README.md) | [Modern analytics with Azure Databricks](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture) |
| [Azure Databricks Unity Catalog](data/databricks-unity-catalog/README.md) | [Azure Databricks Unity Catalog](https://learn.microsoft.com/en-us/azure/databricks/data-governance/unity-catalog/) |
| [Azure Event Hubs Capture to ADLS Gen2](data/event-hubs-capture/README.md) | [Event Hubs Capture overview](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-capture-overview) |
| [Azure HDInsight](data/azure-hdinsight/README.md) | [Azure HDInsight](https://learn.microsoft.com/en-us/azure/hdinsight/hdinsight-overview) |
| [Azure Stream Analytics](data/stream-analytics/README.md) | [Azure Stream Analytics](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-introduction) |
| [Azure Stream Analytics + Power BI](data/stream-analytics-powerbi/README.md) | [Stream Analytics overview](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-introduction) |
| [Azure Synapse Analytics](data/azure-synapse-analytics/README.md) | [Azure Synapse Analytics](https://learn.microsoft.com/en-us/azure/synapse-analytics/overview-what-is) |
| [Azure Synapse Analytics End-to-End](data/synapse-analytics-end-to-end/README.md) | [Synapse Analytics end-to-end](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end) |
| [Azure Synapse Link for Cosmos DB](data/synapse-link-cosmos/README.md) | [Synapse Link](https://learn.microsoft.com/en-us/azure/cosmos-db/synapse-link) |
| [Data lake with Azure Data Lake Storage](data/data-lake-with-azure-data-lake-storage/README.md) | [Data lake with Azure Data Lake Storage](https://learn.microsoft.com/en-us/azure/architecture/data-guide/scenarios/data-lake) |
| [ETL/ELT with Azure Data Factory + Synapse](data/etl-data-factory-synapse/README.md) | [ETL/ELT guide](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl) |
| [Event Hubs Kafka Endpoint](data/event-hubs-kafka/README.md) | [Event Hubs for Kafka](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-for-kafka-ecosystem-overview) |
| [Microsoft Fabric Analytics Platform](data/microsoft-fabric-analytics/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) · [Federated access implementation](data/microsoft-fabric-analytics/README.md) |
| [Microsoft Purview](data/azure-purview/README.md) | [Microsoft Purview](https://learn.microsoft.com/en-us/azure/purview/overview) |
| [Microsoft Purview Data Governance](data/purview-data-governance/README.md) | [Microsoft Purview overview](https://learn.microsoft.com/en-us/azure/purview/overview) |
| [Modern Analytics with Azure Databricks](data/databricks-modern-analytics/README.md) | [Databricks Modern Analytics](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture) |
| [Real-time Analytics with Microsoft Fabric](data/fabric-real-time-analytics/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Real-time Analytics with Stream Analytics](data/real-time-analytics-stream-analytics/README.md) | [Stream processing with Azure Stream Analytics](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/data/stream-processing-stream-analytics) |

### Databases

| Starter | Source |
| --- | --- |
| [Azure Cosmos DB for MongoDB](database/cosmos-mongodb/README.md) | [Cosmos MongoDB](https://learn.microsoft.com/en-us/azure/cosmos-db/mongodb/introduction) |
| [Azure Cosmos DB for PostgreSQL (Citus)](database/cosmos-db-postgresql/README.md) | [Cosmos DB for PostgreSQL](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/introduction) |
| [Azure CosmosDB Cassandra API](database/azure-cosmosdb-cassandra/README.md) | [Cosmos DB Cassandra](https://learn.microsoft.com/en-us/azure/cosmos-db/cassandra/introduction) |
| [Azure Database for MariaDB (historical)](database/mariadb/README.md) | [Azure Database for MariaDB overview](https://learn.microsoft.com/en-us/azure/mariadb/overview) |
| [Azure Database for MySQL Flexible Server](database/mysql-flexible-server/README.md) | [MySQL Flexible Server overview](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/overview) |
| [Azure Database for MySQL HA](database/mysql-flexible-ha/README.md) | [MySQL Flexible HA](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/concepts-high-availability) |
| [Azure Database for PostgreSQL Flexible Server](database/postgresql-flexible-server/README.md) | [PostgreSQL Flexible Server overview](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/overview) |
| [Azure Managed Redis (Premium)](database/managed-redis/README.md) | [Azure Cache for Redis overview](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-overview) |
| [Azure PostgreSQL Geo-Redundant](database/azure-postgresql-geo-redundant/README.md) | [PostgreSQL Flexible Server](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/overview) |
| [Azure SQL Database Elastic Pools](database/sql-elastic-pools/README.md) | [Azure SQL elastic pools](https://learn.microsoft.com/en-us/azure/azure-sql/database/elastic-pool-overview) |
| [Azure SQL Database Security Module](database/sql-database-security-module/README.md) | [Azure SQL Database security](https://learn.microsoft.com/en-us/azure/azure-sql/database/security-overview) |
| [Azure SQL Hyperscale](database/sql-hyperscale/README.md) | [SQL Hyperscale overview](https://learn.microsoft.com/en-us/azure/azure-sql/database/service-tier-hyperscale) |
| [Azure SQL Hyperscale](database/sql-hyperscale/README.md) | [SQL Hyperscale](https://learn.microsoft.com/en-us/azure/azure-sql/database/service-tier-hyperscale-frequently-asked-questions-faq) |
| [Azure SQL Ledger](database/sql-ledger/README.md) | [Azure SQL Ledger overview](https://learn.microsoft.com/en-us/azure/azure-sql/database/ledger-overview) |
| [Azure SQL Managed Instance](database/sql-managed-instance/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Azure SQL Managed Instance Auto-failover](database/azure-sql-managed-instance-auto/README.md) | [Azure SQL MI](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/sql-managed-instance-paas-overview) |
| [Cache-aside with Azure Managed Redis and PostgreSQL](database/cache-aside-redis-postgresql/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/cache-aside-azure-managed-redis-postgresql) |
| [Event-driven Redis cache updates from Cosmos DB](database/event-driven-redis-cosmos/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/event-driven-cache-updates-azure-managed-redis-cosmos-db) |
| [Write-through caching with Azure SQL Database and Azure Managed Redis](database/write-through-redis-sql/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/write-through-caching-azure-sql-managed-redis) |

### DevOps

| Starter | Source |
| --- | --- |
| [Azure App Configuration with Feature Flags](devops/app-configuration-feature-flags/README.md) | [Azure App Configuration overview](https://learn.microsoft.com/en-us/azure/azure-app-configuration/overview) |
| [Azure Backup + Recovery Services Vault](devops/backup-recovery-vault/README.md) | [Azure Backup overview](https://learn.microsoft.com/en-us/azure/backup/backup-overview) |
| [Azure Backup and Disaster Recovery](devops/backup-disaster-recovery/README.md) | [Azure Backup docs](https://learn.microsoft.com/en-us/azure/backup/backup-overview) |
| [Azure Chaos Studio](devops/chaos-studio/README.md) | [Azure Chaos Studio](https://learn.microsoft.com/en-us/azure/chaos-studio/chaos-studio-overview) |
| [Azure Container Registry Premium (Geo-Replication)](devops/acr-premium/README.md) | [ACR geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication) |
| [Azure Container Registry Tasks](devops/acr-tasks/README.md) | [ACR Tasks](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-tasks-overview) |
| [Azure Container Registry with Geo-Replication](devops/container-registry-geo-replication/README.md) | [ACR geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication) |
| [Azure Dashboard](devops/azure-dashboard/README.md) | [Azure Dashboards](https://learn.microsoft.com/en-us/azure/azure-portal/azure-portal-dashboards) |
| [Azure Deployment Environments](devops/deployment-environments/README.md) | [Azure Deployment Environments](https://learn.microsoft.com/en-us/azure/deployment-environments/overview-what-is-azure-deployment-environments) |
| [Azure Dev Box](devops/azure-dev-box/README.md) | [Azure Dev Box overview](https://learn.microsoft.com/en-us/azure/dev-box/overview-what-is-microsoft-dev-box) |
| [Azure DevTest Labs](devops/devtest-labs/README.md) | [DevTest Labs](https://learn.microsoft.com/en-us/azure/devtest-labs/devtest-lab-overview) |
| [Azure Image Builder](devops/image-builder/README.md) | [Azure Image Builder overview](https://learn.microsoft.com/en-us/azure/virtual-machines/image-builder-overview) |
| [Azure Lab Services](devops/lab-services/README.md) | [Azure Lab Services](https://learn.microsoft.com/en-us/azure/lab-services/lab-services-overview) |
| [Azure Load Testing](devops/azure-load-testing/README.md) | [Azure Load Testing overview](https://learn.microsoft.com/en-us/azure/load-testing/overview-what-is-azure-load-testing) |
| [Azure Load Testing](devops/azure-load-testing-new/README.md) | [Azure Load Testing](https://learn.microsoft.com/en-us/azure/load-testing/overview-what-is-azure-load-testing) |
| [Azure Managed Grafana](devops/managed-grafana/README.md) | [Azure Managed Grafana](https://learn.microsoft.com/en-us/azure/managed-grafana/overview) |
| [Azure Managed Grafana](devops/azure-managed-grafana/README.md) | [Azure Managed Grafana](https://learn.microsoft.com/en-us/azure/managed-grafana/overview) |
| [Azure Managed Grafana + Prometheus](devops/grafana-prometheus/README.md) | [Azure Managed Grafana overview](https://learn.microsoft.com/en-us/azure/managed-grafana/overview) |
| [Azure Monitor Alerts + Action Groups](devops/monitor-alerts-action-groups/README.md) | [Azure Monitor overview](https://learn.microsoft.com/en-us/azure/azure-monitor/overview) |
| [Azure Monitor Baseline](devops/azure-monitor-baseline/README.md) | [Azure Monitor overview](https://learn.microsoft.com/en-us/azure/azure-monitor/overview) |
| [Azure Monitor Logs](devops/azure-monitor-logs/README.md) | [Azure Monitor Logs](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/log-analytics-overview) |
| [Azure Monitor Workbooks](devops/monitor-workbooks/README.md) | [Monitor Workbooks overview](https://learn.microsoft.com/en-us/azure/azure-monitor/visualize/workbooks-overview) |
| [Azure Service Health + Alerts](devops/service-health-alerts/README.md) | [Azure Service Health overview](https://learn.microsoft.com/en-us/azure/service-health/overview) |
| [Azure Site Recovery](devops/site-recovery/README.md) | [Site Recovery overview](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview) |
| [CI/CD Pipeline with Azure DevOps](devops/cicd-pipeline-azure-devops/README.md) | [DevOps baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/devops-dotnet-baseline) |

### Disaster recovery

| Starter | Source |
| --- | --- |
| [Azure Backup for VMs](disaster-recovery/backup-vms/README.md) | [VM Backup](https://learn.microsoft.com/en-us/azure/backup/backup-azure-vms-introduction) |
| [Azure Backup for VMs (Policy-Driven)](disaster-recovery/backup-policy-vms/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [Azure Backup Vault](disaster-recovery/backup-vault/README.md) | [Azure Backup Vault](https://learn.microsoft.com/en-us/azure/backup/backup-vault-overview) |
| [Azure Site Recovery](disaster-recovery/site-recovery/README.md) | [Azure Site Recovery](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview) |
| [Azure Site Recovery for AVS](disaster-recovery/site-recovery-avs/README.md) | [ASR for AVS](https://learn.microsoft.com/en-us/azure/site-recovery/avs-tutorial-prepare-azure) |
| [Cross-Region AKS Disaster Recovery](disaster-recovery/aks-cross-region/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [DR for Azure SQL with Auto-Failover Groups](disaster-recovery/sql-auto-failover/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |

### Governance

| Starter | Source |
| --- | --- |
| [Azure Advisor + Recommendations](governance/azure-advisor/README.md) | [Azure Advisor](https://learn.microsoft.com/en-us/azure/advisor/advisor-overview) |
| [Azure Blueprints](governance/azure-blueprints/README.md) | [Azure Blueprints](https://learn.microsoft.com/en-us/azure/governance/blueprints/overview) |
| [Azure Cost Management + Budgets](governance/cost-management/README.md) | [Cost Management overview](https://learn.microsoft.com/en-us/azure/cost-management-billing/cost-management-billing-overview) |
| [Azure Landing Zone (Enterprise Scale)](governance/enterprise-scale-landing-zone/README.md) | [ALZ conceptual architecture](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/enterprise-scale/architecture) |
| [Azure Lighthouse (CSP Delegation)](governance/azure-lighthouse/README.md) | [Azure Lighthouse overview](https://learn.microsoft.com/en-us/azure/lighthouse/overview) |
| [Azure Management Groups](governance/management-groups/README.md) | [Azure Management Groups](https://learn.microsoft.com/en-us/azure/governance/management-groups/overview) |
| [Azure Policy Exemptions](governance/policy-exemptions/README.md) | [Policy exemptions](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/exemption-structure) |
| [Azure Policy Initiatives](governance/azure-policy-initiatives/README.md) | [Azure Policy Initiatives](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/initiative-definition-structure) |
| [Azure Resource Graph](governance/resource-graph/README.md) | [Azure Resource Graph](https://learn.microsoft.com/en-us/azure/governance/resource-graph/overview) |
| [Azure Sandbox](governance/azure-sandbox/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/guide/azure-sandbox/azure-sandbox) |
| [Azure Sovereign Landing Zone](governance/sovereign-landing-zone/README.md) | [Sovereign LZ](https://learn.microsoft.com/en-us/azure/governance/landing-zones/sovereign-landing-zone-overview) |
| [Azure Tags Governance](governance/azure-tags-governance/README.md) | [Azure Tagging strategy](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-tagging) |
| [Azure Well-Architected Governance](governance/waf-governance/README.md) | [WAF](https://learn.microsoft.com/en-us/azure/well-architected/) |

### High-performance computing

| Starter | Source |
| --- | --- |
| [Azure CycleCloud + Slurm](hpc/cyclecloud-slurm/README.md) | [CycleCloud](https://learn.microsoft.com/en-us/azure/cyclecloud/overview) |
| [Azure CycleCloud HPC on Azure](hpc/cyclecloud-hpc/README.md) | [Azure CycleCloud overview](https://learn.microsoft.com/en-us/azure/cyclecloud/overview) |

### Hybrid cloud

| Starter | Source |
| --- | --- |
| [Azure Arc Hybrid Management](industry/azure-arc/README.md) | [Azure Arc-enabled Kubernetes with GitOps](https://learn.microsoft.com/en-us/azure/architecture/hybrid/arc-hybrid-kubernetes) |
| [Azure Arc-enabled Data Services](hybrid/arc-data-services/README.md) | [Arc Data Services](https://learn.microsoft.com/en-us/azure/azure-arc/data/overview) |
| [Azure Arc-Enabled Kubernetes](hybrid/arc-enabled-kubernetes/README.md) | [Arc-enabled Kubernetes](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/overview) |
| [Azure Arc-enabled Kubernetes](hybrid/arc-kubernetes/README.md) | [Azure Arc Kubernetes](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/overview) |
| [Azure Arc-Enabled SQL Server](hybrid/arc-enabled-sql/README.md) | [Arc SQL Server overview](https://learn.microsoft.com/en-us/azure/azure-arc/servers/overview) |
| [Azure Arc-enabled SQL Server](hybrid/arc-sql-server/README.md) | [Azure Arc SQL Server](https://learn.microsoft.com/en-us/sql/sql-server/azure-arc/overview) |
| [Azure Migrate](hybrid/azure-migrate/README.md) | [Azure Migrate](https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview) |
| [Azure Stack HCI](hybrid/azure-stack-hci/README.md) | [Azure Stack HCI baseline](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-stack-hci-baseline) |
| [Azure VMware Solution (AVS)](hybrid/azure-vmware-solution/README.md) | [AVS landing zone](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-vmware-solution-foundation-landing-zone) |
| [Azure VMware Solution (AVS)](hybrid/azure-vmware-solution/README.md) | [AVS](https://learn.microsoft.com/en-us/azure/azure-vmware/introduction) |

### Industry solutions

| Starter | Source |
| --- | --- |
| [Azure Digital Twins IoT Analytics](industry/azure-digital-twins/README.md) | [Azure Digital Twins docs](https://learn.microsoft.com/en-us/azure/digital-twins/) |
| [Azure Healthcare APIs (FHIR)](industry/healthcare-apis-fhir/README.md) | [Azure Health Data Services](https://learn.microsoft.com/en-us/azure/healthcare-apis/healthcare-apis-overview) |
| [Azure IoT Central Application](industry/iot-central/README.md) | [Azure IoT Central overview](https://learn.microsoft.com/en-us/azure/iot-central/core/overview-iot-central) |
| [Azure IoT Hub Device Provisioning Service](industry/iot-hub-dps/README.md) | [IoT Hub DPS overview](https://learn.microsoft.com/en-us/azure/iot-dps/about-iot-dps) |
| [Azure Maps](industry/azure-maps/README.md) | [Azure Maps overview](https://learn.microsoft.com/en-us/azure/azure-maps/about-azure-maps) |
| [Azure Operator Nexus](industry/azure-operator-nexus/README.md) | [Operator Nexus](https://learn.microsoft.com/en-us/azure/operator-nexus/overview) |
| [Azure Orbital Ground Station](industry/azure-orbital/README.md) | [Azure Orbital overview](https://learn.microsoft.com/en-us/azure/orbital/overview) |
| [Connected Factory / Industry 4.0](industry/connected-factory-iiot/README.md) | [Azure IoT Hub overview](https://learn.microsoft.com/en-us/azure/iot-hub/iot-concepts-and-iot-hub) |
| [Finance — Payment Processing and Fraud Detection](industry/finance-payment-fraud/README.md) | [Azure for Financial Services](https://learn.microsoft.com/en-us/azure/architecture/industries/finance) |
| [Gaming Backend Services](industry/gaming-backend/README.md) | [Azure multiplayer game backend](https://learn.microsoft.com/en-us/gaming/azure/reference-architectures/multiplayer) |
| [IoT Solution with IoT Hub](industry/iot-hub-architecture/README.md) | [Azure IoT reference architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/iot) |
| [Retail Personalization Engine](industry/retail-personalization/README.md) | [Azure AI Search + Cosmos](https://learn.microsoft.com/en-us/azure/architecture/industries/retail) |
| [SAP on Azure](industry/sap-on-azure/README.md) | [SAP on Azure Architecture Guide](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/sap/sap-overview) |
| [SWIFT Connectivity on Azure](industry/swift-on-azure/README.md) | [SWIFT CSP-CSCF on Azure](https://learn.microsoft.com/en-us/azure/compliance/offerings/offering-swift-cscp) |

### Integration

| Starter | Source |
| --- | --- |
| [API Gateway with Azure Application Gateway](integration/api-gateway-application-gateway/README.md) | [API Gateway for Microservices](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway) |
| [Azure API Management (Consumption SKU)](integration/apim-consumption/README.md) | [APIM Consumption tier](https://learn.microsoft.com/en-us/azure/api-management/api-management-features) |
| [Azure API Management with Developer Portal](integration/apim-developer-portal/README.md) | [APIM landing zone accelerator](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/integration/app-gateway-internal-api-management-function) |
| [Azure Communication Services](integration/azure-communication-services/README.md) | [ACS overview](https://learn.microsoft.com/en-us/azure/communication-services/overview) |
| [Azure Communication Services](integration/communication-services/README.md) | [ACS overview](https://learn.microsoft.com/en-us/azure/communication-services/overview) |
| [Azure Communication Services](integration/azure-communication-services/README.md) | [Azure Communication Services](https://learn.microsoft.com/en-us/azure/communication-services/overview) |
| [Azure Data Share — Cross-Tenant Sharing](integration/data-share/README.md) | [Azure Data Share overview](https://learn.microsoft.com/en-us/azure/data-share/overview) |
| [Azure Event Grid](integration/azure-event-grid/README.md) | [Azure Event Grid](https://learn.microsoft.com/en-us/azure/event-grid/overview) |
| [Azure Event Grid Event-Driven Architecture](integration/event-grid-driven/README.md) | [Event-driven architecture style](https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven) |
| [Azure Event Grid MQTT Namespace](integration/event-grid-mqtt/README.md) | [Event Grid MQTT overview](https://learn.microsoft.com/en-us/azure/event-grid/mqtt-overview) |
| [Azure Logic Apps Consumption](integration/azure-logic-apps-consumption/README.md) | [Logic Apps Consumption](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-pricing) |
| [Azure Logic Apps Enterprise Integration](integration/logic-apps-enterprise/README.md) | [Basic enterprise integration](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/enterprise-integration/basic-enterprise-integration) |
| [Azure Logic Apps Standard (VNet Integrated)](integration/logic-apps-standard/README.md) | [Logic Apps Standard overview](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-overview) |
| [Azure Notification Hubs](integration/azure-notification-hubs/README.md) | [Azure Notification Hubs](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview) |
| [Azure Notification Hubs Mobile Push](integration/notification-hubs-mobile-push/README.md) | [Azure Notification Hubs overview](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview) |
| [Azure Service Bus Dead Letter Queue Processing](integration/service-bus-dlq/README.md) | [Service Bus DLQ](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-dead-letter-queues) |
| [Azure Service Bus Geo-DR](integration/azure-service-bus-geo-dr/README.md) | [Service Bus Geo-DR](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-geo-dr) |
| [Azure Service Bus Messaging Patterns](integration/service-bus-messaging/README.md) | [Enterprise messaging with Service Bus](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/enterprise-integration/queues-events) |
| [Azure Service Bus Premium](integration/service-bus-premium/README.md) | [Service Bus Premium](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-premium-messaging) |
| [Event Hubs and Azure Functions - Performance and Scale](integration/event-hubs-functions-performance/README.md) | [Custom repository starter](catalog/starter-provenance-review.json) |
| [Event Hubs Schema Registry](integration/event-hubs-schema-registry/README.md) | [Event Hubs Schema Registry](https://learn.microsoft.com/en-us/azure/event-hubs/schema-registry-overview) |
| [Event-Driven Architecture on Azure](integration/event-driven-architecture/README.md) | [Event-driven architecture style](https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven) |
| [Multi-region APIM + Event Grid Fanout](integration/apim-event-grid-fanout/README.md) | [APIM + Event Grid](https://learn.microsoft.com/en-us/azure/api-management/api-management-event-grid-integration) |
| [Serverless API with Azure Functions and API Management](integration/serverless-api/README.md) | [Serverless web application](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/serverless/web-app) |

### Networking

| Starter | Source |
| --- | --- |
| [Azure API Management Internal VNet](networking/apim-internal-vnet/README.md) | [APIM Internal VNet](https://learn.microsoft.com/en-us/azure/api-management/api-management-using-with-internal-vnet) |
| [Azure Application Gateway Ingress Controller (AGIC) on AKS](networking/agic-aks/README.md) | [AGIC overview](https://learn.microsoft.com/en-us/azure/application-gateway/ingress-controller-overview) |
| [Azure Application Gateway v2 (WAF)](networking/application-gateway-v2/README.md) | [Application Gateway](https://learn.microsoft.com/en-us/azure/application-gateway/overview) |
| [Azure Bastion](networking/azure-bastion/README.md) | [Azure Bastion overview](https://learn.microsoft.com/en-us/azure/bastion/bastion-overview) |
| [Azure DDoS Protection Standard](networking/ddos-protection/README.md) | [Azure DDoS Protection](https://learn.microsoft.com/en-us/azure/ddos-protection/ddos-protection-overview) |
| [Azure DNS Private Resolver](networking/dns-private-resolver/README.md) | [DNS Private Resolver overview](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview) |
| [Azure Firewall Manager](networking/azure-firewall-manager/README.md) | [Azure Firewall Manager](https://learn.microsoft.com/en-us/azure/firewall-manager/overview) |
| [Azure Firewall Premium](networking/firewall-premium/README.md) | [Azure Firewall Premium](https://learn.microsoft.com/en-us/azure/firewall/premium-features) |
| [Azure Front Door + Private Link](networking/front-door-private-link/README.md) | [Front Door Private Link](https://learn.microsoft.com/en-us/azure/frontdoor/private-link) |
| [Azure Front Door + WAF Global Ingress](networking/front-door-waf/README.md) | [Azure Front Door with WAF](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/firewall-application-gateway) |
| [Azure Load Balancer Internal](networking/load-balancer-internal/README.md) | [Azure Load Balancer](https://learn.microsoft.com/en-us/azure/load-balancer/load-balancer-overview) |
| [Azure NAT Gateway Secure Egress](networking/nat-gateway-secure-egress/README.md) | [Azure NAT Gateway overview](https://learn.microsoft.com/en-us/azure/nat-gateway/nat-overview) |
| [Azure Network Watcher](networking/network-watcher/README.md) | [Network Watcher overview](https://learn.microsoft.com/en-us/azure/network-watcher/network-watcher-overview) |
| [Azure Private DNS Resolver](networking/azure-private-dns-resolver/README.md) | [Azure Private DNS Resolver](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview) |
| [Azure Private DNS Zones](networking/private-dns-zones/README.md) | [Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) |
| [Azure Private Endpoint Hub (#250)](networking/private-endpoint-hub/README.md) | [Private Link Hub](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) |
| [Azure Private Link Service](networking/private-link-service/README.md) | [Private Link Service overview](https://learn.microsoft.com/en-us/azure/private-link/private-link-service-overview) |
| [Azure Route Server](networking/azure-route-server/README.md) | [Azure Route Server](https://learn.microsoft.com/en-us/azure/route-server/overview) |
| [Azure Traffic Manager](networking/traffic-manager/README.md) | [Azure Traffic Manager overview](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-overview) |
| [Azure Virtual Network Manager](networking/azure-virtual-network-manager/README.md) | [Azure VNet Manager](https://learn.microsoft.com/en-us/azure/virtual-network-manager/overview) |
| [Azure Virtual WAN Hub-Spoke](networking/virtual-wan/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke-virtual-wan-architecture) |
| [Azure VPN Gateway](networking/vpn-gateway/README.md) | [Azure VPN Gateway](https://learn.microsoft.com/en-us/azure/vpn-gateway/vpn-gateway-about-vpngateways) |
| [ExpressRoute + VPN Failover](networking/expressroute-vpn-failover/README.md) | [ER + VPN coexistence](https://learn.microsoft.com/en-us/azure/expressroute/expressroute-howto-coexist-resource-manager) |
| [ExpressRoute and VPN Coexistence](networking/expressroute-vpn-coexist/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/expressroute-vpn-failover) |
| [Hub-spoke Network Topology](networking/hub-spoke-topology/README.md) | [Hub-spoke](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hub-spoke) |
| [IPv6 Hub-Spoke Network Topology](networking/ipv6-dual-stack/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/ipv6-architecture) |
| [Network Security Module](networking/network-security-module/README.md) | [Custom repository module](networking/network-security-module/assessment/CAF_ASSESSMENT.md) |
| [Private Endpoint Hub — Landing Zone Connectivity](networking/private-endpoint-hub/README.md) | [Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) |
| [Secure Hybrid Network](networking/secure-hybrid-network/README.md) | [Network DMZ between Azure and on-premises](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz) |
| [Virtual WAN Hub-and-Spoke at Scale](networking/virtual-wan-hub-spoke/README.md) | [Azure Virtual WAN overview](https://learn.microsoft.com/en-us/azure/virtual-wan/virtual-wan-about) |

### Reliability

| Starter | Source |
| --- | --- |
| [Availability Zones Pattern](reliability/availability-zones/README.md) | [Availability Zones](https://learn.microsoft.com/en-us/azure/reliability/availability-zones-overview) |
| [Azure Mission-Critical Baseline](reliability/mission-critical-baseline/README.md) | [Mission-Critical Baseline on Azure](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro) |
| [Deployment Stamps Pattern](reliability/deployment-stamps/README.md) | [Deployment Stamps](https://learn.microsoft.com/en-us/azure/architecture/patterns/deployment-stamp) |
| [Health Endpoint Monitoring](reliability/health-endpoint-monitoring/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring) |
| [Mission-Critical Baseline (Web Tier)](reliability/mission-critical-web/README.md) | [Mission-Critical AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro) |
| [Multi-region Active-Active](reliability/multi-region-active-active/README.md) | [Multi-region AA](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/multi-region) |

### Security

| Starter | Source |
| --- | --- |
| [Azure Attestation](security/azure-attestation/README.md) | [Azure Attestation](https://learn.microsoft.com/en-us/azure/attestation/overview) |
| [Azure Confidential Computing](security/confidential-computing/README.md) | [Confidential Computing overview](https://learn.microsoft.com/en-us/azure/confidential-computing/overview) |
| [Azure Confidential Computing (SGX VMs)](security/azure-confidential-computing/README.md) | [Confidential Computing](https://learn.microsoft.com/en-us/azure/confidential-computing/overview) |
| [Azure DDoS IP Protection](security/azure-ddos-ip-protection/README.md) | [Azure DDoS Protection](https://learn.microsoft.com/en-us/azure/ddos-protection/ddos-protection-overview) |
| [Azure Defender for Containers](security/defender-for-containers/README.md) | [Defender Containers](https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-containers-introduction) |
| [Azure Defender for IoT](security/defender-for-iot/README.md) | [Defender for IoT overview](https://learn.microsoft.com/en-us/azure/defender-for-iot/organizations/overview) |
| [Azure Key Vault + Managed HSM](security/key-vault-managed-hsm/README.md) | [Azure Key Vault overview](https://learn.microsoft.com/en-us/azure/key-vault/general/overview) |
| [Azure Key Vault Advanced](security/azure-key-vault-advanced/README.md) | [Key Vault security](https://learn.microsoft.com/en-us/azure/key-vault/general/security-features) |
| [Azure Managed Identity Federation (Workload Identity)](security/managed-identity-federation/README.md) | [Workload identity federation](https://learn.microsoft.com/en-us/azure/active-directory/workload-identities/workload-identity-federation) |
| [Azure Monitor SIEM (Sentinel)](security/azure-sentinel/README.md) | [Sentinel](https://learn.microsoft.com/en-us/azure/sentinel/overview) |
| [Azure Monitor SIEM with Sentinel](security/azure-sentinel-siem/README.md) | [Microsoft Sentinel overview](https://learn.microsoft.com/en-us/azure/sentinel/overview) |
| [Azure Payment HSM](security/azure-payment-hsm/README.md) | [Payment HSM](https://learn.microsoft.com/en-us/azure/payment-hsm/overview) |
| [Azure Policy + Defender for Cloud](security/defender-for-cloud/README.md) | [Defender for Cloud overview](https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-cloud-introduction) |
| [Azure Policy Governance Landing Zone](security/policy-governance-landing-zone/README.md) | [Azure Policy overview](https://learn.microsoft.com/en-us/azure/governance/policy/overview) |
| [Microsoft Defender for Cloud](security/microsoft-defender-for-cloud/README.md) | [Defender for Cloud](https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-cloud-introduction) |
| [Microsoft Entra External ID (B2C)](security/entra-external-id-b2c/README.md) | [Entra External ID overview](https://learn.microsoft.com/en-us/azure/active-directory-b2c/overview) |
| [Microsoft Entra External ID (B2C)](security/entra-external-id/README.md) | [Entra External ID](https://learn.microsoft.com/en-us/azure/active-directory-b2c/overview) |
| [PIM + Conditional Access](security/pim-conditional-access/README.md) | [Azure AD PIM](https://learn.microsoft.com/en-us/azure/active-directory/privileged-identity-management/pim-configure) |
| [Privileged Identity Management (PIM)](security/pim/README.md) | [PIM documentation](https://learn.microsoft.com/en-us/azure/active-directory/privileged-identity-management/pim-configure) |
| [Zero Trust Network Access](security/zero-trust-access/README.md) | [Zero Trust security](https://learn.microsoft.com/en-us/azure/architecture/guide/security/security-start-here) |
| [Zero Trust Network with Azure Firewall Premium](security/zero-trust-network-firewall/README.md) | [Zero-trust network for web applications](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall) |

### Storage

| Starter | Source |
| --- | --- |
| [Azure Backup for Blobs](storage/azure-backup-blobs/README.md) | [Azure Backup for Blobs](https://learn.microsoft.com/en-us/azure/backup/blob-backup-overview) |
| [Azure Container Storage](storage/azure-container-storage/README.md) | [Container Storage](https://learn.microsoft.com/en-us/azure/storage/container-storage/container-storage-introduction) |
| [Azure Elastic SAN](storage/azure-elastic-san/README.md) | [Elastic SAN](https://learn.microsoft.com/en-us/azure/storage/elastic-san/elastic-san-introduction) |
| [Azure File Sync](storage/azure-file-sync/README.md) | [Azure File Sync](https://learn.microsoft.com/en-us/azure/storage/file-sync/file-sync-introduction) |
| [Azure Managed Disks ZRS](storage/managed-disks-zrs/README.md) | [Managed Disks ZRS](https://learn.microsoft.com/en-us/azure/virtual-machines/disks-redundancy) |
| [Azure NetApp Files](storage/azure-netapp-files/README.md) | [Azure NetApp Files documentation](https://learn.microsoft.com/en-us/azure/azure-netapp-files/) |
| [Azure NetApp Files Cross-Region](storage/netapp-cross-region/README.md) | [ANF CRR](https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-introduction) |
| [Azure Storage Account Secure](storage/azure-storage-account-secure/README.md) | [Storage security guide](https://learn.microsoft.com/en-us/azure/storage/blobs/security-recommendations) |
| [Azure Storage Lifecycle Management](storage/storage-lifecycle-mgmt/README.md) | [Storage lifecycle management](https://learn.microsoft.com/en-us/azure/storage/blobs/lifecycle-management-overview) |

### Web

| Starter | Source |
| --- | --- |
| [App Gateway WAF v2](web/app-gateway-waf-v2/README.md) | [Application Gateway WAF](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview) |
| [Azure API Center — API Governance Catalog](web/api-center/README.md) | [Azure API Center overview](https://learn.microsoft.com/en-us/azure/api-center/overview) |
| [Azure API Management Developer Portal](web/api-management-developer-portal/README.md) | [Azure API Management](https://learn.microsoft.com/en-us/azure/api-management/api-management-key-concepts) |
| [Azure App Service Autoscale](web/app-service-autoscale/README.md) | [Autoscale in Azure](https://learn.microsoft.com/en-us/azure/azure-monitor/autoscale/autoscale-overview) |
| [Azure App Service Environment](web/azure-app-service-environment/README.md) | [ASEv3 overview](https://learn.microsoft.com/en-us/azure/app-service/environment/intro) |
| [Azure App Service Landing Zone](web/app-service-landing-zone/README.md) | [App Service baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant) |
| [Azure CDN + Blob Static Site](web/cdn-blob-static-site/README.md) | [CDN with Storage](https://learn.microsoft.com/en-us/azure/cdn/cdn-create-a-storage-account-with-cdn) |
| [Azure Front Door CDN](web/azure-front-door-cdn/README.md) | [Azure Front Door](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-overview) |
| [Azure SignalR Service — Real-Time Web](web/signalr-realtime/README.md) | [Azure SignalR Service overview](https://learn.microsoft.com/en-us/azure/azure-signalr/signalr-overview) |
| [Azure Static Web Apps (Hybrid Rendering)](web/static-web-apps-hybrid/README.md) | [SWA hybrid rendering](https://learn.microsoft.com/en-us/azure/static-web-apps/overview) |
| [Azure Static Web Apps + API](web/azure-static-web-apps-api/README.md) | [Azure Static Web Apps](https://learn.microsoft.com/en-us/azure/static-web-apps/overview) |
| [Azure Static Web Apps with Blob + CDN](web/static-web-apps-cdn/README.md) | [Azure Static Web Apps overview](https://learn.microsoft.com/en-us/azure/static-web-apps/overview) |
| [Azure Web PubSub](web/azure-web-pubsub/README.md) | [Azure Web PubSub overview](https://learn.microsoft.com/en-us/azure/azure-web-pubsub/overview) |
| [Basic Web Application on Azure](web/basic-web-application/README.md) | [Basic web application](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/basic-web-app) |
| [Moodle on Azure NetApp Files](web/moodle-netapp-files/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/moodle-azure-netapp-files) |
| [Multi-Region Web Application on Azure](web/multi-region-web-app/README.md) | [Multi-region web application](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/multi-region) |
| [Static Website with Azure Static Web Apps](web/static-website/README.md) | [Historical source under review](catalog/architecture-center-coverage.md#historical-sources-with-no-verified-replacement) |
| [WordPress on App Service](web/wordpress-app-service/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-app-service) |
| [WordPress on Azure Kubernetes Service](web/wordpress-aks/README.md) | [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-container) |
