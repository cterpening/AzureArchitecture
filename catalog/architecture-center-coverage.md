# Architecture Center implementation coverage

On 2026-12-08, Microsoft Browse returned 182 English cards across 7 pages. The Architecture Center table of contents contained 529 links, including repetitions. Together the indexes resolved to 505 distinct English Architecture Center pages. The audit lists the 6 external TOC destinations separately.

The scope review identified **208 architecture or implementation scenarios**. Of these, **21** have an associated catalog starter and **187** need a confirmed implementation mapping. A planned entry identifies a gap in source-linked coverage. Similar custom or uncatalogued code may exist. Terraform and Bicep columns show checked-in entry files. Test and deployment evidence belongs to each starter.

The [private inventory](architecture-center-inventory.json) includes every article, its stable ID, both source indexes, guidance-only records, the catalog source resolution for every starter ID, and uncatalogued folders. [Reconciliation method and commands](site-coverage.md#private-architecture-center-inventory)

| Official architecture | Terraform | Bicep | Catalog starters |
| --- | --- | --- | --- |
| [Access Foundry Models and Other Language Models Through a Gateway](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway) | Planned | Planned | — |
| [Administer SQL Server with Azure Arc](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-arc-sql-server) | Planned | Planned | — |
| [Advanced Azure Kubernetes Service (AKS) Microservices Architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices-advanced) | Entry present | Entry present | [compute-aks-dapr-microservices](../compute/aks-dapr-microservices/) |
| [AI Inferencing With Silk Virtual SAN](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/ai-inferencing-on-azure-iaas) | Planned | Planned | — |
| [AIX UNIX on-premises to Azure Linux migration](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/unix-migration/migrate-aix-azure-linux) | Planned | Planned | — |
| [AKS baseline for multiregion clusters](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-multi-region/aks-multi-cluster) | Planned | Planned | — |
| [Analytics End-to-End with Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end) | Planned | Planned | — |
| [Automate API Management Configuration Deployments by Using APIOps CLI](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops) | Planned | Planned | — |
| [Automate Document Classification in Azure](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/automate-document-classification-durable-functions) | Planned | Planned | — |
| [Automate PDF forms processing](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/automate-pdf-forms-processing) | Planned | Planned | — |
| [Automate SAP Workloads by Using SUSE on Azure](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/sap-workload-automation-suse) | Planned | Planned | — |
| [Automate Video Analysis by Using Azure Machine Learning and Azure Vision in Foundry Tools](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/analyze-video-computer-vision-machine-learning) | Planned | Planned | — |
| [Azure API Management Landing Zone Architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/integration/app-gateway-internal-api-management-function) | Entry present | Entry present | [integration-apim-developer-portal](../integration/apim-developer-portal/) |
| [Azure Arc-enabled SQL Managed Instance disaster recovery](https://learn.microsoft.com/en-us/azure/architecture/hybrid/arc-sql-managed-instance-disaster-recovery) | Planned | Planned | — |
| [Azure Data Factory baseline architecture in an Azure landing zone](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/azure-data-factory-on-azure-landing-zones-baseline) | Planned | Planned | — |
| [Azure Data Factory enterprise hardened architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/azure-data-factory-enterprise-hardened) | Planned | Planned | — |
| [Azure Data Factory mission-critical architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/azure-data-factory-mission-critical) | Planned | Planned | — |
| [Azure DNS Private Resolver](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/azure-dns-private-resolver) | Planned | Planned | — |
| [Azure Enterprise Cloud File Share](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-files-private) | Planned | Planned | — |
| [Azure Event Hubs with Azure Functions](https://learn.microsoft.com/en-us/azure/architecture/serverless/event-hubs-functions/event-hubs-functions) | Planned | Planned | — |
| [Azure file shares in a hybrid environment](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-file-share) | Planned | Planned | — |
| [Azure Files Accessed from On-Premises and Secured by AD DS in a Private Network](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/azure-files-on-premises-authentication) | Planned | Planned | — |
| [Azure Firewall and Application Gateway for Virtual Networks](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/firewall-application-gateway) | Planned | Planned | — |
| [Azure Governance Visualizer Deployment Guidance](https://learn.microsoft.com/en-us/azure/architecture/landing-zones/azure-governance-visualizer-accelerator) | Planned | Planned | — |
| [Azure Kubernetes Service (AKS) Baseline Architecture for Azure Local](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/aks-baseline) | Planned | Planned | — |
| [Azure Load Testing with Custom Plugins for Event Hubs and IoT Hub to Simulate Device Behaviors](https://learn.microsoft.com/en-us/azure/architecture/guide/testing/load-testing/load-testing-with-custom-plugins) | Planned | Planned | — |
| [Azure Local Hyperconverged Baseline Reference Architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-baseline) | Entry present | Entry present | [hybrid-azure-stack-hci](../hybrid/azure-stack-hci/) |
| [Azure Local Hyperconverged Storage Switchless Architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-switchless) | Planned | Planned | — |
| [Azure NetApp Files Object REST API for Data and AI Integration](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/analytics-netapp-object-api) | Planned | Planned | — |
| [Azure Private Link in a Hub-and-Spoke Network](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) | Entry present | Entry present | [networking-private-endpoint-hub](../networking/private-endpoint-hub/) |
| [Azure Sandbox](https://learn.microsoft.com/en-us/azure/architecture/guide/azure-sandbox/azure-sandbox) | Planned | Planned | — |
| [Azure Virtual Desktop for Azure Local](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-workload-virtual-desktop) | Planned | Planned | — |
| [Azure Virtual Machines baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/virtual-machines/baseline) | Planned | Planned | — |
| [Azure Virtual Machines baseline architecture in an Azure landing zone](https://learn.microsoft.com/en-us/azure/architecture/virtual-machines/baseline-landing-zone) | Planned | Planned | — |
| [Azure VPN Gateway Site-to-Site Connectivity for Hybrid Networks](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hybrid-vpn-connectivity) | Planned | Planned | — |
| [Baseline Architecture for an AKS Cluster](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks) | Entry present | Entry present | [compute-aks-baseline](../compute/aks-baseline/) |
| [Baseline Azure Machine Learning Inference Reference Architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-azure-machine-learning-inference) | Planned | Planned | — |
| [Baseline Highly Available Zone-Redundant App Services Web Application](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant) | Entry present | Entry present | [web-app-service-landing-zone](../web/app-service-landing-zone/) |
| [Baseline Microsoft Foundry Chat Reference Architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-microsoft-foundry-chat) | Entry present | Entry present | [ai-ml-azure-openai-chat-baseline](../ai-ml/azure-openai-chat-baseline/) |
| [Baseline Microsoft Foundry Chat Reference Architecture in an Azure Landing Zone](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-microsoft-foundry-landing-zone) | Planned | Planned | — |
| [Basic Enterprise Integration on Azure](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/enterprise-integration/basic-enterprise-integration) | Entry present | Entry present | [integration-logic-apps-enterprise](../integration/logic-apps-enterprise/) |
| [Basic Microsoft Foundry Chat Reference Architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/basic-microsoft-foundry-chat) | Planned | Planned | — |
| [Basic Web Application](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/basic-web-app) | Entry present | Entry present | [web-basic-web-application](../web/basic-web-application/) |
| [Blue-green deployment of AKS clusters](https://learn.microsoft.com/en-us/azure/architecture/guide/aks/blue-green-deployment-for-aks) | Planned | Planned | — |
| [Build a CI/CD Pipeline for AKS Apps by Using Azure Pipelines](https://learn.microsoft.com/en-us/azure/architecture/guide/aks/aks-cicd-azure-pipelines) | Planned | Planned | — |
| [Build a Conversation Knowledge Mining Solution by using Foundry Tools](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/unlock-insights-from-conversational-data) | Planned | Planned | — |
| [Build a Multiple-Agent Workflow Automation Solution by using Microsoft Agent Framework](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/multiple-agent-workflow-automation) | Planned | Planned | — |
| [Build and Deploy Custom Document Processing Models on Azure](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/build-deploy-custom-models) | Planned | Planned | — |
| [Build ETL pipelines with Azure Databricks and Delta Lake](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/ingest-etl-stream-with-adb) | Planned | Planned | — |
| [Build Portable Applications with Adaptive Apps](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/adaptive-apps) | Planned | Planned | — |
| [Build Real-Time Monitoring and Observable Systems for Media](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/monitoring/monitoring-observable-systems-media) | Planned | Planned | — |
| [Build the First Layer of Defense by Using Azure Security Services](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-security-build-first-layer-defense) | Planned | Planned | — |
| [Build the Second Layer of Defense by Using Microsoft Defender XDR](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/microsoft-defender-xdr-build-second-layer-defense) | Planned | Planned | — |
| [Cache-Aside Caching Using Azure Managed Redis and Azure Database for PostgreSQL](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/cache-aside-azure-managed-redis-postgresql) | Planned | Planned | — |
| [Certificate Life Cycle Management on Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/certificate-lifecycle) | Planned | Planned | — |
| [Computer Forensics Chain of Custody in Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/forensics) | Planned | Planned | — |
| [Connect an On-Premises Network to Azure by Using ExpressRoute](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/expressroute-private-peering-connectivity) | Planned | Planned | — |
| [Create a Modern Analytics Architecture by Using Azure Databricks](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture) | Entry present | Entry present | [data-databricks-delta-lake](../data/databricks-delta-lake/) |
| [Cross-Region Resiliency for SQL TDE with Azure Key Vault Managed HSM](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/secure-sql-managed-instance-managed-hardware-security-module) | Planned | Planned | — |
| [Cross-tenant Secure Access to Apps by Using Private Endpoints](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/cross-tenant-secure-access-private-endpoints) | Planned | Planned | — |
| [Data streaming with AKS](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/data-streaming-scenario) | Planned | Planned | — |
| [Data Warehousing and Analytics in Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/data-warehouse) | Planned | Planned | — |
| [Deploy AD DS in an Azure Virtual Network](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/identity/adds-extend-domain) | Planned | Planned | — |
| [Deploy Containerized Apps with AKS Hybrid and Edge by Using GitOps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/aks-hybrid-azure-local) | Planned | Planned | — |
| [Deploy Highly Available NVAs](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/network-virtual-appliance-high-availability) | Planned | Planned | — |
| [Deploy IBM Maximo Application Suite (MAS) on Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/deploy-ibm-maximo-application-suite) | Planned | Planned | — |
| [Deploy Microservices to Azure Container Apps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps) | Entry present | Entry present | [compute-container-apps-microservices](../compute/container-apps-microservices/) |
| [Deploy Microservices with Azure Container Apps and Dapr](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps-dapr) | Planned | Planned | — |
| [Deploy MongoDB Atlas in Azure](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/mongodb-atlas-baseline) | Planned | Planned | — |
| [Design a Hybrid Domain Name System (DNS) Solution by Using Azure](https://learn.microsoft.com/en-us/azure/architecture/hybrid/hybrid-dns-infra) | Planned | Planned | — |
| [Design a medallion lakehouse with Azure Data Factory](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/azure-data-factory-on-azure-landing-zones-index) | Planned | Planned | — |
| [Design a Ransomware-Resilient Backup Architecture by Using Azure Backup](https://learn.microsoft.com/en-us/azure/architecture/security/ransomware-resilient-backup-architecture) | Planned | Planned | — |
| [Design a Secure Research Environment for Regulated Data](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/secure-compute-for-research) | Planned | Planned | — |
| [DevSecOps for Infrastructure as Code (IaC)](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/devsecops-infrastructure-as-code) | Planned | Planned | — |
| [DevSecOps on Azure Kubernetes Service (AKS)](https://learn.microsoft.com/en-us/azure/architecture/guide/devsecops/devsecops-on-aks) | Planned | Planned | — |
| [Disaster Recovery for an Azure Data Platform - Architecture](https://learn.microsoft.com/en-us/azure/architecture/data-guide/disaster-recovery/dr-for-azure-data-platform-architecture) | Planned | Planned | — |
| [Dynamic AI Agents at Scale Pattern](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/ai-agents-at-scale) | Planned | Planned | — |
| [Enable machine learning inference on an Azure IoT Edge device](https://learn.microsoft.com/en-us/azure/architecture/guide/iot/machine-learning-inference-iot-edge) | Planned | Planned | — |
| [Enhanced-security hybrid messaging for client access](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/secure-hybrid-messaging-client) | Planned | Planned | — |
| [Enhanced-security hybrid messaging for mobile access](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/secure-hybrid-messaging-mobile) | Planned | Planned | — |
| [Enhanced-security hybrid messaging for web access](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/secure-hybrid-messaging-web) | Planned | Planned | — |
| [Enterprise Deployment that uses App Service Environment](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service-environment/architectures/app-service-environment-standard-deployment) | Planned | Planned | — |
| [Enterprise file shares with disaster recovery](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/enterprise-file-shares-disaster-recovery) | Planned | Planned | — |
| [Esri ArcGIS Platform on Azure Virtual Desktop](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/esri-arcgis-azure-virtual-desktop) | Planned | Planned | — |
| [Event-Driven Cache Updates with Azure Managed Redis and Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/event-driven-cache-updates-azure-managed-redis-cosmos-db) | Planned | Planned | — |
| [Extract and Analyze Call Center Data by Using Microsoft Foundry, Speech Services, and Language Services](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/call-center-openai-analytics) | Planned | Planned | — |
| [Extract and Map Information from Unstructured Content](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/multi-modal-content-processing) | Planned | Planned | — |
| [Extract text from objects using Power Automate and AI Builder](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/ai/extract-object-text) | Planned | Planned | — |
| [General Mainframe Refactor to Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/general-mainframe-refactor) | Planned | Planned | — |
| [Generate Documents from Your Data](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/generate-documents-from-your-data) | Planned | Planned | — |
| [GitOps for Azure Kubernetes Service](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gitops-aks/gitops-blueprint-aks) | Planned | Planned | — |
| [Greenfield Lakehouse on Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/greenfield-lakehouse-fabric) | Planned | Planned | — |
| [Guide to Private Link and DNS in Azure Virtual WAN](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-virtual-wan-dns-guide) | Planned | Planned | — |
| [High Availability Enterprise Deployment That Uses App Service Environment](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service-environment/architectures/app-service-environment-high-availability-deployment) | Planned | Planned | — |
| [High-Performance Computing (HPC) on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/compute/high-performance-computing) | Planned | Planned | — |
| [High-volume batch transaction processing](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/process-batch-transactions) | Planned | Planned | — |
| [Highly available SharePoint farm](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/highly-available-sharepoint-farm) | Planned | Planned | — |
| [Hub-Spoke Network Topology in Azure](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke) | Entry present | Entry present | [networking-hub-spoke-topology](../networking/hub-spoke-topology/) |
| [Hub-Spoke Network Topology Using Azure Virtual WAN](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke-virtual-wan-architecture) | Entry present | Planned | [virtual-wan](../networking/virtual-wan/) |
| [Hybrid file services](https://learn.microsoft.com/en-us/azure/architecture/hybrid/hybrid-file-services) | Planned | Planned | — |
| [Image Classification on Azure](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/intelligent-apps-image-processing) | Planned | Planned | — |
| [Implement a Secure Federated Access Data Platform with Fabric](https://learn.microsoft.com/en-us/azure/architecture/guide/fabric/fabric-secure-federated-access) | Planned | Planned | — |
| [Implement a secure hybrid network](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz) | Entry present | Entry present | [networking-secure-hybrid-network](../networking/secure-hybrid-network/) |
| [Implement a Zero Trust Network for Web Applications by Using Azure Firewall and Azure Application Gateway](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall) | Entry present | Entry present | [security-zero-trust-network-firewall](../security/zero-trust-network-firewall/) |
| [Implement Advanced Monitoring for Foundry Models Through a Gateway](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-monitoring) | Planned | Planned | — |
| [Implement the Transactional Outbox Pattern by Using Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/architecture/databases/guide/transactional-out-box-cosmos) | Planned | Planned | — |
| [Implement TIC 3.0 compliance](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/trusted-internet-connections) | Planned | Planned | — |
| [Improved-security access to App Service web apps from an on-premises network](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/networking/access-multitenant-web-app-from-on-premises) | Planned | Planned | — |
| [Inbound and Outbound Internet Connections for SAP on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-internet-inbound-outbound) | Planned | Planned | — |
| [Index File Content and Metadata by Using Foundry IQ](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/search-blob-metadata) | Planned | Planned | — |
| [Integrate Azure and Microsoft Defender XDR security services](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/microsoft-365-defender-security-integrate-azure) | Planned | Planned | — |
| [Integrate IBM mainframe and midrange message queues with Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/integrate-ibm-message-queues-azure) | Planned | Planned | — |
| [IoT Analytics with Azure Data Explorer and Azure IoT Hub](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/iot-azure-data-explorer) | Planned | Planned | — |
| [IPv6 Hub-Spoke Network Topology](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/ipv6-architecture) | Planned | Planned | — |
| [Machine learning operations](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/machine-learning-operations-v2) | Entry present | Entry present | [ai-ml-mlops-v2](../ai-ml/mlops-v2/) |
| [Mainframe File Replication and Sync on Azure](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/mainframe-azure-file-replication) | Planned | Planned | — |
| [Manage and Deploy Kubernetes in Azure Arc](https://learn.microsoft.com/en-us/azure/architecture/hybrid/arc-hybrid-kubernetes) | Entry present | Entry present | [hybrid-azure-arc-hybrid-management](../industry/azure-arc/) |
| [Manage Microsoft 365 Tenant Configuration with Azure DevOps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/manage-microsoft-365-tenant-configuration-microsoft365dsc-devops) | Planned | Planned | — |
| [Manage Virtual Machine Compliance](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/security/virtual-machine-compliance) | Planned | Planned | — |
| [Map threats to your IT environment](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/map-threats-it-environment) | Planned | Planned | — |
| [Massive-scale VWAN architecture design](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/massive-scale-azure-architecture) | Planned | Planned | — |
| [Measure Azure App Sustainability by Using the SCI Score](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/measure-azure-app-sustainability-sci-score) | Planned | Planned | — |
| [Microservices Architecture on Azure Kubernetes Service](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices) | Entry present | Entry present | [compute-aks-microservices-service-mesh](../compute/aks-microservices-service-mesh/) |
| [Microservices CI/CD Pipeline on Kubernetes with Azure DevOps and Helm](https://learn.microsoft.com/en-us/azure/architecture/microservices/ci-cd-kubernetes) | Planned | Planned | — |
| [Microsoft Entra security for AWS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/aws/aws-azure-ad-security) | Planned | Planned | — |
| [Microsoft Sentinel automated responses](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/microsoft-sentinel-automated-response) | Planned | Planned | — |
| [Migrate a Web App by Using Azure API Management](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/apim-api-scenario) | Planned | Planned | — |
| [Migrate AIX workloads to Azure with Skytap](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/migrate-aix-workloads-to-azure-with-skytap) | Planned | Planned | — |
| [Migrate an Oracle Database to an Azure Virtual Machine](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/migrate-oracle-azure-iaas) | Planned | Planned | — |
| [Migrate an Oracle Database to OD@A Exadata Database Service](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/migrate-oracle-odaa-exadata) | Planned | Planned | — |
| [Migrate Cloud Workloads Across Security Tenants](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/migrate-cloud-workloads-across-security-tenants) | Planned | Planned | — |
| [Migrate IBM i series to Azure with Skytap](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/migrate-ibm-i-series-to-azure-with-skytap) | Planned | Planned | — |
| [Migrate IBM z/OS OLTP Workloads to Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/ibm-zos-online-transaction-processing-azure) | Planned | Planned | — |
| [Migrate Mainframe Data Tier to Azure with mLogica LIBER*IRIS](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/mainframe-data-replication-azure-data-platform) | Planned | Planned | — |
| [Migrate Mainframe Data to Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/mainframe-data-replication-azure-rdrs) | Planned | Planned | — |
| [Minimal Storage â Change Feed to Replicate Data](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/minimal-storage-change-feed-replicate-data) | Planned | Planned | — |
| [Mission-Critical Global Content Delivery](https://learn.microsoft.com/en-us/azure/architecture/guide/networking/global-web-applications/mission-critical-content-delivery) | Planned | Planned | — |
| [Mission-Critical Global HTTP Ingress](https://learn.microsoft.com/en-us/azure/architecture/guide/networking/global-web-applications/mission-critical-global-http-ingress) | Planned | Planned | — |
| [Modern Data Platform Architecture for SMBs](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/small-medium-modern-data-platform) | Planned | Planned | — |
| [Modern Data Warehouse Medallion Architecture in Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/dataops-mdw) | Planned | Planned | — |
| [Modern Data Warehouses for Small or Medium-Sized Businesses](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/small-medium-data-warehouse) | Planned | Planned | — |
| [Modernize Mainframe and Midrange Data](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/modernize-mainframe-data-to-azure) | Planned | Planned | — |
| [Monitor hybrid availability, performance](https://learn.microsoft.com/en-us/azure/architecture/hybrid/hybrid-perf-monitoring) | Planned | Planned | — |
| [Moodle Deployment with Azure NetApp Files](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/moodle-azure-netapp-files) | Planned | Planned | — |
| [Move archive data from mainframe systems to Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/move-archive-data-mainframes) | Planned | Planned | — |
| [Multilayered Protection for Azure Virtual Machines](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/multilayered-protection-azure-vm) | Planned | Planned | — |
| [Multiple-region Architectures for Azure App Service Disaster Recovery](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/multi-region-app-service/multi-region-app-service) | Entry present | Entry present | [web-multi-region-web-app](../web/multi-region-web-app/) |
| [Multiregion BCDR for Azure Virtual Desktop](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/azure-virtual-desktop/azure-virtual-desktop-multi-region-bcdr) | Planned | Planned | — |
| [Multiregion Load Balancing](https://learn.microsoft.com/en-us/azure/architecture/high-availability/traffic-manager-application-gateway) | Planned | Planned | — |
| [Multitier Web Application Built for High Availability and Disaster Recovery](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/multi-tier-app-disaster-recovery) | Planned | Planned | — |
| [Network secure ingress pattern implementation with Azure Front Door Premium tier](https://learn.microsoft.com/en-us/azure/architecture/pattern-implementations/network-secure-ingress) | Planned | Planned | — |
| [OPC UA reference solution](https://learn.microsoft.com/en-us/azure/architecture/guide/iot/iot-industrial-solution-architecture) | Planned | Planned | — |
| [Oracle Database with Azure NetApp Files](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/oracle-azure-netapp-files) | Planned | Planned | — |
| [Polyglot Persistence with Azure Cosmos DB and Azure SQL Database](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/combine-relational-nosql) | Planned | Planned | — |
| [Process and Retrieve Document Images with Foundry IQ (Azure AI Search)](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/ai-search-skillsets) | Planned | Planned | — |
| [Protect APIs by using Azure Application Gateway and Azure API Management](https://learn.microsoft.com/en-us/azure/architecture/web-apps/api-management/architectures/protect-apis) | Planned | Planned | — |
| [Provide Custom Authentication to Foundry Models Through a Gateway](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-custom-authentication) | Planned | Planned | — |
| [Quantum computing integration with classical apps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/quantum/quantum-computing-integration-with-classical-apps) | Planned | Planned | — |
| [Real-Time Analytics with Azure Service Bus and Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/analytics-service-bus) | Planned | Planned | — |
| [Reengineer Mainframe Batch Applications on Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/reengineer-mainframe-batch-apps-azure) | Planned | Planned | — |
| [Rehost an IMS Database and IMS Data Communications on Azure by Using Raincode IMSql](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/rehost-ims-raincode-imsql) | Planned | Planned | — |
| [Rehost mainframe applications to Azure with Raincode compilers](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-modernization/raincode-reference-architecture) | Planned | Planned | — |
| [Replicate and Sync Mainframe Data to Azure](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/migration/sync-mainframe-data-with-azure) | Planned | Planned | — |
| [Replicate Mainframe and Midrange Data to Azure by Using Qlik](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/mainframe-midrange-data-replication-azure-qlik) | Planned | Planned | — |
| [Replicate Mainframe Data by Using Precisely Connect](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/mainframe-replication-precisely-connect) | Planned | Planned | — |
| [Run a Linux VM on Azure](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/n-tier/linux-vm) | Planned | Planned | — |
| [Run a Windows VM on Azure](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/n-tier/windows-vm) | Planned | Planned | — |
| [Run SAP BW/4HANA with Linux Virtual Machines](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/sap/run-sap-bw4hana-with-linux-virtual-machines) | Planned | Planned | — |
| [Run SAP NetWeaver in Windows on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-netweaver) | Planned | Planned | — |
| [SAP Deployment in Azure by Using an Oracle Database](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/sap-production) | Planned | Planned | — |
| [SAP HANA for Linux VMs in Scale-up Systems](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/sap/run-sap-hana-for-linux-virtual-machines) | Planned | Planned | — |
| [SAP Landscape Architecture](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-whole-landscape) | Planned | Planned | — |
| [SAP S/4HANA in Linux on Azure](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-s4hana) | Planned | Planned | — |
| [SAS on Azure Architecture](https://learn.microsoft.com/en-us/azure/architecture/guide/sas/sas-overview) | Planned | Planned | — |
| [Scalable Cloud Applications and SRE](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/scalable-apps-performance-modeling-site-reliability) | Planned | Planned | — |
| [SD-WAN Integration with Azure Hub-and-Spoke Network Topologies](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/sd-wan-integration-hub-spoke-network-topologies) | Planned | Planned | — |
| [Securely Managed Web Applications](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/fully-managed-secure-apps) | Planned | Planned | — |
| [Siemens Teamcenter Baseline Architecture on Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/manufacturing/teamcenter-baseline) | Planned | Planned | — |
| [Single region scenario - Private Link and DNS in Azure Virtual WAN](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-virtual-wan-dns-single-region-workload) | Planned | Planned | — |
| [SQL Server on Azure Virtual Machines With Azure NetApp Files](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/sql-server-azure-netapp-files) | Planned | Planned | — |
| [Stream Processing with Databricks](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/data/stream-processing-databricks) | Planned | Planned | — |
| [Stream processing with Stream Analytics](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/data/stream-processing-stream-analytics) | Entry present | Entry present | [data-real-time-analytics-stream-analytics](../data/real-time-analytics-stream-analytics/) |
| [Subscription Vending Implementation Guidance](https://learn.microsoft.com/en-us/azure/architecture/landing-zones/subscription-vending) | Planned | Planned | — |
| [Sync MongoDB Atlas Data Changes to Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/analytics/sync-mongodb-atlas-fabric-analytics) | Planned | Planned | — |
| [Use a Gateway in Front of Foundry Model Deployments or Instances](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-multiple-models) | Planned | Planned | — |
| [Use a Message Broker and Events to Integrate Enterprise Systems](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/integration/queues-events) | Planned | Planned | — |
| [Use a Split-Brain DNS Configuration to Host a Web App](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/networking/split-brain-dns) | Planned | Planned | — |
| [Use AI to Forecast Customer Orders](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/next-order-forecasting) | Planned | Planned | — |
| [Use API Management to Protect Access Tokens in Single-Page Applications](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/security/secure-single-page-application-authorization) | Planned | Planned | — |
| [Use Application Gateway for Containers with a Multitenant Azure Kubernetes Service Cluster](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/aks-agic/aks-agc) | Planned | Planned | — |
| [Use Azure Databricks to Orchestrate MLOps](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/orchestrate-machine-learning-azure-databricks) | Planned | Planned | — |
| [Use Azure Firewall to Help Protect an AKS Cluster](https://learn.microsoft.com/en-us/azure/architecture/guide/aks/aks-firewall) | Planned | Planned | — |
| [Use Azure Front Door to Secure AKS Workloads](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/aks-front-door/aks-front-door) | Planned | Planned | — |
| [Use Azure IoT Hub to Privately Upload Files to an Azure Storage Account](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/iot/iot-private-file-upload) | Planned | Planned | — |
| [Use Azure Kubernetes Service to Host GPU-Based Workloads](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-gpu/gpu-aks) | Planned | Planned | — |
| [Use Azure Red Hat OpenShift in the Financial Services Industry](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aro/azure-redhat-openshift-financial-services-workloads) | Planned | Planned | — |
| [Use Azure Synapse Analytics for Near Real-Time Lakehouse Data Processing](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/real-time-lakehouse-data-processing) | Planned | Planned | — |
| [Use Microsoft Fabric to Design an Enterprise BI Solution](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/analytics/enterprise-bi-microsoft-fabric) | Planned | Planned | — |
| [Use Site-to-Site VPN as Failover for Azure ExpressRoute](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/expressroute-vpn-failover) | Entry present | Planned | [expressroute-vpn-coexist](../networking/expressroute-vpn-coexist/) |
| [Use Teamcenter PLM with Azure NetApp Files](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/manufacturing/teamcenter-plm-netapp-files) | Planned | Planned | — |
| [Use the Many-Models Approach to Scale Machine Learning Models](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/many-models-machine-learning-azure-machine-learning) | Planned | Planned | — |
| [Virtual hub extension pattern](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-virtual-wan-dns-virtual-hub-extension-pattern) | Planned | Planned | — |
| [Virtual Network Connectivity Options and Spoke-To-Spoke Communication](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/virtual-network-peering) | Planned | Planned | — |
| [Virtual WAN architecture optimized for department-specific requirements](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/performance-security-optimized-vwan) | Planned | Planned | — |
| [Windows 365 Azure Network Connection](https://learn.microsoft.com/en-us/azure/architecture/virtual-desktop/windows-365-azure-network-connection) | Planned | Planned | — |
| [WordPress on App Service](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-app-service) | Planned | Planned | — |
| [WordPress on Azure Kubernetes Service](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-container) | Planned | Planned | — |
| [Write-Through Caching with Azure Managed Redis and Azure SQL Database](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/write-through-caching-azure-sql-managed-redis) | Planned | Planned | — |

## Existing starters to compare before implementing a gap

- [ai-ml/openai-apim-gateway](../ai-ml/openai-apim-gateway/) — The existing API Management starter fronts Azure OpenAI, but its catalog source returns 404. Compare its gateway policies with the current Foundry design before assigning canonical coverage. [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway)
- [disaster-recovery/aks-cross-region](../disaster-recovery/aks-cross-region/) — This uncatalogued starter provisions two AKS clusters, a replicated registry and priority DNS routing. Its README source returns 404. The current Microsoft baseline needs a distinct topology comparison. [Microsoft article](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-multi-region/aks-multi-cluster)

## Historical sources with no verified replacement

The original Microsoft URLs returned HTTP 404 or 410. The pages below cover related subjects. A confirmed replacement requires a redirect, matching Microsoft document identity, or an explicit migration reference. These candidates receive no implementation credit.

| Catalog ID and historical source | Current Microsoft candidate | Scope comparison |
| --- | --- | --- |
| [ai-ml-openai-apim-gateway](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-architecture) | [Foundry model gateway](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway) (Architecture variant) | Both use an AI gateway. The current design covers multiple model providers and gateway capabilities. The starter fronts Azure OpenAI with API Management. |
| [backup-policy-vms](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-backup-vms) | [About Azure VM backup](https://learn.microsoft.com/en-us/azure/backup/backup-azure-vms-introduction) (Product guidance) | The service documentation explains how VM backup works. The starter creates a Recovery Services vault and VM backup policy and can register existing VM IDs for protection. |
| [compute-azure-red-hat-openshift](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aro/aro) | [OpenShift for financial services](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aro/azure-redhat-openshift-financial-services-workloads) (Architecture variant) | The architecture addresses regulated financial workloads. The starter provisions a general-purpose cluster with public API and ingress endpoints. |
| [data-azure-data-explorer](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-data-explorer-interactive-analytics) | [Analytics architecture guide](https://learn.microsoft.com/en-us/azure/architecture/analytics/analytics-get-started) (Architecture Center landing page) · [Similar historical URL](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/interactive-azure-data-explorer) | The similarly named Interactive Azure Data Explorer article redirects here. The destination surveys analytics services. The starter provisions an Azure Data Explorer cluster and database. |
| [data-microsoft-fabric-analytics](https://learn.microsoft.com/en-us/azure/architecture/data-guide/fabric/fabric-where-to-start) | [Choose a Fabric deployment pattern](https://learn.microsoft.com/en-us/azure/architecture/data-guide/technology-choices/fabric-deployment-patterns) (Design guidance) | The guide compares organizational choices for capacities, workspaces and items. The starter provisions capacity in Bicep and supporting Azure resources. |
| [database-sql-managed-instance](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/sql-managed-instance-landing-zone) | [SQL Managed Instance connectivity architecture](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/connectivity-architecture-overview?view=azuresql) (Product guidance) | The guide describes the connectivity of a SQL managed instance. The starter provisions the instance and its supporting network, identity and monitoring resources. |
| [document-intelligence-pipeline](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/doc-intelligence-ingestion) | [Automate PDF forms processing](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/automate-pdf-forms-processing) (Architecture variant) | The official workflow uses Logic Apps, Functions and Cosmos DB for PDF forms. The starter combines Document Intelligence, Azure OpenAI, Azure AI Search and Blob Storage. |
| [web-static-website](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/static-web-app-with-api) | [Azure Static Web Apps overview](https://learn.microsoft.com/en-us/azure/static-web-apps/overview) (Product guidance) | The product guide covers hosting and API integration. The starter creates the Static Web Apps host and optionally its custom domain. It supplies no API backend. |

## Starter folders without catalog IDs

| Folder | Terraform | Bicep |
| --- | --- | --- |
| [ai-ml/ai-foundry-llm-fine-tuning](../ai-ml/ai-foundry-llm-fine-tuning/) | [Entry](../ai-ml/ai-foundry-llm-fine-tuning/main.tf) | [Entry](../ai-ml/ai-foundry-llm-fine-tuning/bicep/main.bicep) |
| [ai-ml/aml-batch-inference](../ai-ml/aml-batch-inference/) | [Entry](../ai-ml/aml-batch-inference/main.tf) | [Entry](../ai-ml/aml-batch-inference/bicep/main.bicep) |
| [data/databricks-modern-analytics](../data/databricks-modern-analytics/) | [Entry](../data/databricks-modern-analytics/main.tf) | [Entry](../data/databricks-modern-analytics/bicep/main.bicep) |
| [data/etl-data-factory-synapse](../data/etl-data-factory-synapse/) | [Entry](../data/etl-data-factory-synapse/main.tf) | [Entry](../data/etl-data-factory-synapse/bicep/main.bicep) |
| [data/fabric-real-time-analytics](../data/fabric-real-time-analytics/) | [Entry](../data/fabric-real-time-analytics/main.tf) | [Entry](../data/fabric-real-time-analytics/bicep/main.bicep) |
| [data/synapse-link-cosmos](../data/synapse-link-cosmos/) | [Entry](../data/synapse-link-cosmos/main.tf) | [Entry](../data/synapse-link-cosmos/bicep/main.bicep) |
| [database/cosmos-mongodb](../database/cosmos-mongodb/) | [Entry](../database/cosmos-mongodb/main.tf) | [Entry](../database/cosmos-mongodb/bicep/main.bicep) |
| [database/mysql-flexible-ha](../database/mysql-flexible-ha/) | [Entry](../database/mysql-flexible-ha/main.tf) | [Entry](../database/mysql-flexible-ha/bicep/main.bicep) |
| [database/sql-database-security-module](../database/sql-database-security-module/) | Missing | [Entry](../database/sql-database-security-module/bicep/main.bicep) |
| [disaster-recovery/aks-cross-region](../disaster-recovery/aks-cross-region/) | [Entry](../disaster-recovery/aks-cross-region/main.tf) | [Entry](../disaster-recovery/aks-cross-region/bicep/main.bicep) |
| [disaster-recovery/sql-auto-failover](../disaster-recovery/sql-auto-failover/) | [Entry](../disaster-recovery/sql-auto-failover/main.tf) | [Entry](../disaster-recovery/sql-auto-failover/bicep/main.bicep) |
| [networking/network-security-module](../networking/network-security-module/) | Missing | [Entry](../networking/network-security-module/bicep/main.bicep) |
| [reliability/deployment-stamps](../reliability/deployment-stamps/) | [Entry](../reliability/deployment-stamps/main.tf) | [Entry](../reliability/deployment-stamps/bicep/main.bicep) |
| [reliability/mission-critical-web](../reliability/mission-critical-web/) | [Entry](../reliability/mission-critical-web/main.tf) | [Entry](../reliability/mission-critical-web/bicep/main.bicep) |
| [security/pim](../security/pim/) | [Entry](../security/pim/main.tf) | [Entry](../security/pim/bicep/main.bicep) |
| [security/zero-trust-access](../security/zero-trust-access/) | [Entry](../security/zero-trust-access/main.tf) | [Entry](../security/zero-trust-access/bicep/main.bicep) |
| [storage/managed-disks-zrs](../storage/managed-disks-zrs/) | [Entry](../storage/managed-disks-zrs/main.tf) | [Entry](../storage/managed-disks-zrs/bicep/main.bicep) |
| [storage/netapp-cross-region](../storage/netapp-cross-region/) | [Entry](../storage/netapp-cross-region/main.tf) | [Entry](../storage/netapp-cross-region/bicep/main.bicep) |

## Catalog IDs that share starter folders

| Folder | Catalog IDs |
| --- | --- |
| [ai-ml/ai-search-semantic](../ai-ml/ai-search-semantic/) | ai-search-semantic, catalog-ai-ml-ai-search-semantic |
| [ai-ml/responsible-ai-dashboard](../ai-ml/responsible-ai-dashboard/) | ai-ml-responsible-ai-dashboard, responsible-ai-dashboard |
| [compute/azure-red-hat-openshift](../compute/azure-red-hat-openshift/) | azure-red-hat-openshift, compute-azure-red-hat-openshift |
| [compute/azure-spring-apps](../compute/azure-spring-apps/) | azure-spring-apps, azure-spring-apps-enterprise |
| [data/azure-data-explorer](../data/azure-data-explorer/) | azure-data-explorer, data-azure-data-explorer |
| [hybrid/azure-vmware-solution](../hybrid/azure-vmware-solution/) | azure-vmware-solution, hybrid-azure-vmware-solution |
| [integration/azure-communication-services](../integration/azure-communication-services/) | azure-communication-services, azure-communication-services--integration-azure-communication-services |
| [networking/private-endpoint-hub](../networking/private-endpoint-hub/) | networking-private-endpoint-hub, private-endpoint-hub |

## Missing catalogued entry files

| Catalog ID | Starter folder | Missing language |
| --- | --- | --- |
| backup-policy-vms | [disaster-recovery/backup-policy-vms](../disaster-recovery/backup-policy-vms/) | bicep |
| document-intelligence-pipeline | [ai-ml/document-intelligence-pipeline](../ai-ml/document-intelligence-pipeline/) | bicep |
| expressroute-vpn-coexist | [networking/expressroute-vpn-coexist](../networking/expressroute-vpn-coexist/) | bicep |
| health-endpoint-monitoring | [reliability/health-endpoint-monitoring](../reliability/health-endpoint-monitoring/) | bicep |
| virtual-wan | [networking/virtual-wan](../networking/virtual-wan/) | bicep |
