# Quarterly Architecture Center changelog review

## 2026 Q4 review through 8 December

Microsoft's changelog, last updated on 7 December, listed 11 new articles and 102 update listings for October, November and December to date. All 113 listings resolve to an article in the English Browse and table-of-contents inventory. The 102 updates span 94 distinct articles. This review covers the quarter through 8 December. Check the remaining December entries at quarter close. [Microsoft changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog), [complete coverage](architecture-center-coverage.md)

Four newly announced articles describe concrete architectures and enter the implementation worklist. Seven are guidance. The stable article IDs below are the worklist keys. Their current starter relationships are maintained in the [private inventory](architecture-center-inventory.json).

| Month | New article | Classification | Stable article ID |
| --- | --- | --- | --- |
| October | [Azure NetApp Files Object REST API for data and AI integration](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/analytics-netapp-object-api) | Architecture | `aac-f69c29d8-4dd1-a073-e99e-8f514215ff87` |
| October | [Multitenancy and Azure Blob Storage](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/blob-storage) | Guidance | `aac-04c6c0fe-b6d8-4ff2-147d-fd2c284de248` |
| October | [Multitenancy and Azure Files](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/files) | Guidance | `aac-32ce1acc-957b-42f4-728a-5ecdf6c70138` |
| October | [Multitenancy and Azure Queue Storage](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/queue-storage) | Guidance | `aac-97056a87-d418-9734-344e-ad38f727ca72` |
| October | [Multitenancy and Azure Table Storage](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/table-storage) | Guidance | `aac-8e489763-c21e-b184-28a2-33cb2c2597c9` |
| October | [Event-driven cache updates with Azure Managed Redis and Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/event-driven-cache-updates-azure-managed-redis-cosmos-db) | Architecture | `aac-a61907fa-f7a8-c8e2-f658-87e9976026ae` |
| October | [Cache-aside caching using Azure Managed Redis and Azure Database for PostgreSQL](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/cache-aside-azure-managed-redis-postgresql) | Architecture | `aac-09274030-e423-5b9f-7a6b-8be8974840b7` |
| October | [Agentic behavior engineering](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/agentic-behavior-engineering) | Guidance | `aac-44a964d0-981f-93d9-46a2-2db1f6fdec9d` |
| October | [Multitenancy and Foundry Models](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/foundry-models) | Guidance | `aac-37c87506-6bb5-858a-a299-f44983e3bab2` |
| November | [Tenant customization and extensibility in multitenant solutions](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/considerations/customization) | Guidance | `aac-c78f7ef1-fbc6-ee51-5387-44b9e0100695` |
| December | [Implement a secure federated access data platform with Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/guide/fabric/fabric-secure-federated-access) | Architecture | `aac-430deafe-37bc-8e9f-8f77-09f2c629dc6b` |

## December review through 8 December

The live December changelog contained one new article and eight updates. Each of the nine resolved to a Microsoft document ID already in the inventory. The complete Browse and table-of-contents check also found no added, moved or missing articles across its 505 English pages. Browse returned 182 cards across seven pages. The table of contents returned 529 link occurrences, including six distinct links outside the Architecture Center. [Microsoft changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog), [inventory](architecture-center-inventory.json)

| Outcome | December articles | Repository decision |
| --- | --- | --- |
| Existing partial coverage (2) | Baseline Microsoft Foundry chat, Foundry model gateway | The mapped starters are `ai-ml-azure-openai-chat-baseline` and `ai-ml-openai-apim-gateway`. Their per-language implementation evidence is in the inventory. |
| Implementation worklist (5) | Secure federated Fabric access (new), basic Foundry chat, custom gateway authentication, advanced gateway monitoring, routing across model deployments | These five have separate worklist IDs. Fabric capacity alone does not implement the access model. The gateway starter covers one provider and lacks the authentication, monitoring and routing designs described in the three specialized articles. |
| Guidance (2) | Monitoring and diagnostics, Azure Private Link in a multitenant solution | Both are tracked as design guidance. |

At quarter close, compare the entire December section against the nine titles recorded here to catch additions or revisions published after 8 December. Reconcile any late October or November entries in the same pass. [Quarterly procedure](#repeat-each-quarter)

## December 9 implementation follow-up

Three of the seven newly mapped scenarios appear in this quarter’s changelog. The IPv6 starter peers dual-stack hub and spoke VNets, the gateway reports token usage by APIM subscription and model, and the Cosmos DB starter propagates versioned changes into Azure Managed Redis. At the end of that first pass, four of the five December worklist articles recorded on December 8 still needed implementations, covering federated Fabric access, basic Foundry chat, custom gateway authentication and multi-deployment model routing. On December 9 the published changelog still listed the same one new December article and eight updated articles. The two indexes still covered 505 pages. Check for later December publications at quarter close. [Microsoft changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog) · [IPv6 architecture](../networking/ipv6-dual-stack/README.md) · [Gateway monitoring](../ai-ml/openai-apim-gateway/README.md) · [Change-feed cache](../database/event-driven-redis-cosmos/README.md) · [Full worklist](../BACKLOG.md)

### December 9 implementation results

All five articles on the December 8 implementation worklist now have scoped Terraform and Bicep evidence. The gateway measures usage per subscription, validates a designated external tenant’s app-only callers, and routes a selected subscription to a staged model with rollback. The basic Foundry starter grounds hosted chat responses in Azure AI Search and isolates user conversations. The Fabric starter grants trusted workspace access to a producer’s ADLS data and publishes a lakehouse shortcut. Live acceptance requires a target tenant, model quota, a permitted search index and a Fabric workspace. [Gateway](../ai-ml/openai-apim-gateway/README.md) · [Foundry chat](../ai-ml/basic-foundry-chat/README.md) · [Federated access](../data/microsoft-fabric-analytics/README.md)

Each of the four new architecture articles in the October–December list through December 9 now has a tested implementation. In addition to federated Fabric access, these cover reading NetApp files through a gateway shortcut, consuming Cosmos DB changes in Redis, and caching PostgreSQL reads with recoverable invalidation. The seven new guidance articles remain indexed. The next comparison at quarter close should pick up later publications. [NetApp object access](../storage/azure-netapp-files/OBJECT_ACCESS.md) · [Cosmos change feed](../database/event-driven-redis-cosmos/README.md) · [PostgreSQL cache-aside](../database/cache-aside-redis-postgresql/README.md)

## Updated articles reviewed

An update can change a design, a service name, a supported runtime, or only prose. Use the linked Microsoft page and the inventory's current coverage decision for each item. Repeated entries are retained under each month in which Microsoft listed them.

| Month | Updated article | Inventory classification |
| --- | --- | --- |
| October | [Azure Virtual Machines baseline architecture in an Azure landing zone](https://learn.microsoft.com/en-us/azure/architecture/virtual-machines/baseline-landing-zone) | Architecture |
| October | [Run SAP NetWeaver in Windows on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-netweaver) | Architecture |
| October | [Workload identity and access in EKS and AKS](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/eks-to-aks/workload-identity) | Guidance |
| October | [SAP S/4HANA in Linux on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-s4hana) | Architecture |
| October | [Cross-tenant secure access to apps by using private endpoints](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/cross-tenant-secure-access-private-endpoints) | Architecture |
| October | [Migrate an Oracle database to OD@A Exadata Database Service](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/migrate-oracle-odaa-exadata) | Architecture |
| October | [Azure Local hyperconverged baseline reference architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-baseline) | Architecture |
| October | [Run Apache Cassandra on Azure VMs](https://learn.microsoft.com/en-us/azure/architecture/databases/guide/cassandra) | Guidance |
| October | [Multitenancy and Azure SQL Database](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/sql-database) | Guidance |
| October | [RESTful web API implementation best practices](https://learn.microsoft.com/en-us/azure/architecture/best-practices/api-implementation) | Guidance |
| October | [Multitenancy and Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/cosmos-db) | Guidance |
| October | [Agentic AI for the OPC UA reference solution](https://learn.microsoft.com/en-us/azure/architecture/guide/iot/agentic-ai-for-the-solution) | Guidance |
| October | [IPv6 hub-spoke network topology](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/ipv6-architecture) | Architecture |
| October | [Azure Managed Redis considerations for multitenancy](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/managed-redis) | Guidance |
| October | [Multitenancy and Azure Event Hubs](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/event-hubs) | Guidance |
| October | [Azure Service Bus considerations for multitenancy](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/service-bus) | Guidance |
| October | [Baseline Microsoft Foundry chat reference architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-microsoft-foundry-chat) | Architecture |
| October | [Replicate mainframe data by using Precisely Connect](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/mainframe-replication-precisely-connect) | Architecture |
| October | [Multitenancy and Application Insights](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/application-insights) | Guidance |
| October | [Use Azure Key Vault in a multitenant solution](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/key-vault) | Guidance |
| October | [Azure Local hyperconverged storage switchless architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-switchless) | Architecture |
| October | [Troubleshoot a hybrid VPN connection](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/troubleshoot-vpn) | Guidance |
| October | [Certificate life cycle management on Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/certificate-lifecycle) | Architecture |
| October | [Azure hybrid options](https://learn.microsoft.com/en-us/azure/architecture/guide/technology-choices/hybrid-considerations) | Guidance |
| October | [Build the first layer of defense by using Azure security services](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-security-build-first-layer-defense) | Architecture |
| October | [Choose an Azure AI technology](https://learn.microsoft.com/en-us/azure/architecture/data-guide/technology-choices/ai-services) | Guidance |
| October | [Data streaming with AKS](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/data-streaming-scenario) | Architecture |
| October | [Baseline architecture for an Azure Kubernetes Service (AKS) cluster](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks) | Architecture |
| October | [Compare AWS and Azure database services](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/databases) | Guidance |
| October | [Comparing AWS and Azure regions and zones](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/regions-zones) | Guidance |
| October | [Compare AWS and Azure resource management](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/resources) | Guidance |
| October | [Compare storage services on Azure and AWS](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/storage) | Guidance |
| October | [Baseline highly available zone-redundant web application](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant) | Architecture |
| October | [CDN guidance](https://learn.microsoft.com/en-us/azure/architecture/best-practices/cdn) | Guidance |
| October | [Gateway Offloading pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/gateway-offloading) | Guidance |
| October | [Static Content Hosting pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/static-content-hosting) | Guidance |
| October | [Autoscaling guidance](https://learn.microsoft.com/en-us/azure/architecture/best-practices/auto-scaling) | Guidance |
| October | [Prevent IPv4 exhaustion in Azure](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/internet-protocol-version-4-exhaustion) | Guidance |
| October | [Azure App Service and Azure Functions considerations for multitenancy](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/app-service) | Guidance |
| October | [Use Azure API Management in a multitenant solution](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/api-management) | Guidance |
| October | [Build and deploy custom document processing models on Azure](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/build-deploy-custom-models) | Architecture |
| October | [Generative AI operations for organizations with MLOps investments](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/genaiops-for-mlops) | Guidance |
| October | [Choose a Kubernetes at the edge compute option](https://learn.microsoft.com/en-us/azure/architecture/guide/technology-choices/choose-kubernetes-edge-compute-option) | Guidance |
| October | [Implement a secure hybrid network](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz) | Architecture |
| October | [Azure VPN Gateway site-to-site connectivity for hybrid networks](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hybrid-vpn-connectivity) | Architecture |
| October | [Choose the right AI model for your workload](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/choose-ai-model) | Guidance |
| October | [Busy Front End antipattern](https://learn.microsoft.com/en-us/azure/architecture/antipatterns/busy-front-end) | Guidance |
| October | [Synchronous I/O antipattern](https://learn.microsoft.com/en-us/azure/architecture/antipatterns/synchronous-io) | Guidance |
| October | [Basic web application](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/basic-web-app) | Architecture |
| October | [Manage Kubernetes nodes and node pools](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/eks-to-aks/node-pools) | Guidance |
| October | [Cost management for Kubernetes](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/eks-to-aks/cost-management) | Guidance |
| October | [Compare AWS and Azure identity management solutions](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/security-identity) | Guidance |
| October | [Disaster recovery architecture for an Azure data platform](https://learn.microsoft.com/en-us/azure/architecture/data-guide/disaster-recovery/dr-for-azure-data-platform-architecture) | Architecture |
| October | [Hub-spoke network topology in Azure](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke) | Architecture |
| October | [Hub-spoke network topology using Azure Virtual WAN](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke-virtual-wan-architecture) | Architecture |
| October | [Massive-scale VWAN architecture design](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/massive-scale-azure-architecture) | Architecture |
| October | [Connect an on-premises network to Azure by using ExpressRoute](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/expressroute-private-peering-connectivity) | Architecture |
| October | [Connect an on-premises network to Azure](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hybrid-connectivity-options) | Guidance |
| November | [Choose a data store for your Azure workload](https://learn.microsoft.com/en-us/azure/architecture/guide/technology-choices/data-stores-getting-started) | Guidance |
| November | [Handle resource readiness in Bicep deployments](https://learn.microsoft.com/en-us/azure/architecture/guide/devops/deployment-scripts-property-check) | Guidance |
| November | [Implement the Transactional Outbox pattern by using Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/architecture/databases/guide/transactional-out-box-cosmos) | Architecture |
| November | [Baseline architecture for an Azure Kubernetes Service (AKS) cluster](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks) | Architecture |
| November | [Azure Virtual Desktop landing zone design guide](https://learn.microsoft.com/en-us/azure/architecture/landing-zones/azure-virtual-desktop/design-guide) | Guidance |
| November | [Data warehousing and analytics in Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/data-warehouse) | Architecture |
| November | [Process and retrieve document images with Foundry IQ (Azure AI Search)](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/ai-search-skillsets) | Architecture |
| November | [Pipes and Filters pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/pipes-and-filters) | Guidance |
| November | [Use Azure Kubernetes Service to host GPU-based workloads](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-gpu/gpu-aks) | Architecture |
| November | [Storage options for a Kubernetes cluster](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/eks-to-aks/storage) | Guidance |
| November | [Multitenancy checklist on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/checklist) | Guidance |
| November | [Considerations for multitenant control planes](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/considerations/control-planes) | Guidance |
| November | [Architectural considerations for identity in a multitenant solution](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/considerations/identity) | Guidance |
| November | [Tenancy models for a multitenant solution](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/considerations/tenancy-models) | Guidance |
| November | [Tenant life cycle considerations in multitenant solutions](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/considerations/tenant-life-cycle) | Guidance |
| November | [Considerations for updating a multitenant solution](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/considerations/updates) | Guidance |
| November | [Architectural approaches for the deployment and configuration of multitenant solutions](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/approaches/deployment-configuration) | Guidance |
| November | [Guidance for using Azure Database for PostgreSQL in a multitenant solution](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/postgresql) | Guidance |
| November | [Architectural approaches for governance and compliance in multitenant solutions](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/approaches/governance-compliance) | Guidance |
| November | [Azure App Configuration considerations for multitenancy](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/app-configuration) | Guidance |
| November | [Azure Data Factory mission-critical architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/azure-data-factory-mission-critical) | Architecture |
| November | [Multitenancy and Azure Queue Storage](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/queue-storage) | Guidance |
| November | [Use Azure Kubernetes Service (AKS) in a multitenant solution](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/aks) | Guidance |
| November | [Run Apache Cassandra on Azure VMs](https://learn.microsoft.com/en-us/azure/architecture/databases/guide/cassandra) | Guidance |
| November | [Use Azure Front Door to secure AKS workloads](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/aks-front-door/aks-front-door) | Architecture |
| November | [Multiregion BCDR for Azure Virtual Desktop](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/azure-virtual-desktop/azure-virtual-desktop-multi-region-bcdr) | Architecture |
| November | [Use Azure IoT Hub to privately upload files to an Azure Storage account](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/iot/iot-private-file-upload) | Architecture |
| November | [Deploy microservices with Azure Container Apps and Dapr](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps-dapr) | Architecture |
| November | [Patch and upgrade Azure Kubernetes Service worker nodes and Kubernetes versions](https://learn.microsoft.com/en-us/azure/architecture/operator-guides/aks/aks-upgrade-practices) | Guidance |
| November | [Run SAP NetWeaver in Windows on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-netweaver) | Architecture |
| November | [What is a data lake?](https://learn.microsoft.com/en-us/azure/architecture/data-guide/scenarios/data-lake) | Guidance |
| November | [Massive-scale VWAN architecture design](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/massive-scale-azure-architecture) | Architecture |
| November | [Choose a Microsoft Fabric deployment pattern](https://learn.microsoft.com/en-us/azure/architecture/data-guide/technology-choices/fabric-deployment-patterns) | Guidance |
| November | [Azure Local hyperconverged baseline reference architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-baseline) | Architecture |
| November | [Workload identity and access in EKS and AKS](https://learn.microsoft.com/en-us/azure/architecture/aws-professional/eks-to-aks/workload-identity) | Guidance |
| November | [SAP S/4HANA in Linux on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-s4hana) | Architecture |
| December | [Baseline Microsoft Foundry chat reference architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-microsoft-foundry-chat) | Architecture |
| December | [Best practices for monitoring and diagnostics](https://learn.microsoft.com/en-us/azure/architecture/best-practices/monitoring) | Guidance |
| December | [Guidance for using Azure Private Link in a multitenant solution](https://learn.microsoft.com/en-us/azure/architecture/guide/multitenant/service/private-link) | Guidance |
| December | [Basic Microsoft Foundry chat reference architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/basic-microsoft-foundry-chat) | Architecture |
| December | [Provide custom authentication to Foundry Models through a gateway](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-custom-authentication) | Architecture |
| December | [Implement advanced monitoring for Foundry Models through a gateway](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-monitoring) | Architecture |
| December | [Use a gateway in front of multiple model deployments or instances](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-multiple-models) | Architecture |
| December | [Access Foundry Models and other language models through a gateway](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway) | Architecture |

## December 11 changelog check

The English December list still contained one new article and eight updates. All nine titles and destinations matched the December 9 review. The last full Browse and table-of-contents comparison was December 9. Recheck both indexes at quarter close. [Microsoft changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog#december-2026)

## Repeat each quarter

1. Review each month in the [official changelog](https://learn.microsoft.com/en-us/azure/architecture/changelog) since the prior review. Record the cutoff and include late additions to the previous quarter.
2. Run the [full-index reconciliation](site-coverage.md#private-architecture-center-inventory). Resolve each listed URL to a Microsoft document ID. Investigate missing articles directly, including redirects and material outside Browse.
3. Compare new architecture articles with existing source and resource topology. Record the confirmed implementation or a stable planned gap. Record design guidance separately. Link newly identified gaps from [architecture implementation worklist](../BACKLOG.md#architecture-implementation-worklist).
4. Review previously mapped starters against changed designs, update citations or scope notes, and retain unresolved origin or mapping decisions with the supporting evidence.
