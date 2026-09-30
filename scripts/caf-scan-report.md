# CAF Compliance Scan Report

**Generated:** 2026-09-30  
**Patterns scanned:** 262  
**Fully compliant:** 90 / 262 (34.4%)  

---

## Summary

| Check | Passing | Failing |
|---|---|---|
| All 6 CAF tags | 258 | 4 |
| Managed identity | 163 | 99 |
| Diagnostic settings | 104 | 158 |

---

## Per-Pattern Results

| Pattern | Overall | Tags | Managed Identity | Diagnostic Settings |
|---|---|---|---|---|
| `ai-ml/ai-content-safety` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/ai-document-intelligence` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/ai-foundry-llm-fine-tuning` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/ai-search-semantic` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/ai-search-vector-rag` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/aks-azure-ai-foundry` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/aml-batch-inference` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/azure-ai-foundry` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `ai-ml/azure-ai-foundry-agent-baseline` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/azure-ai-foundry-rag` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/azure-applied-ai-services` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `ai-ml/azure-bot-service` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `ai-ml/azure-form-recognizer` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `ai-ml/azure-machine-learning-studio` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `ai-ml/azure-openai-chat-baseline` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/azure-openai-embeddings` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `ai-ml/azure-search` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `ai-ml/azure-video-indexer` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `ai-ml/cognitive-services` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/mlops-v2` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/multimodal-vision-language` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/openai-apim-gateway` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/openai-assistants` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/openai-batch` | ✅ | ✅ | ✅ | ✅ |
| `ai-ml/responsible-ai-dashboard` | ✅ | ✅ | ✅ | ✅ |
| `compute/aks-baseline` | ⚠️ | ❌ missing: Workload, Owner, CostCenter, DataClassification | ✅ | ✅ |
| `compute/aks-dapr-microservices` | ✅ | ✅ | ✅ | ✅ |
| `compute/aks-fleet-manager` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `compute/aks-keda-autoscaling` | ✅ | ✅ | ✅ | ✅ |
| `compute/aks-microservices-service-mesh` | ✅ | ✅ | ✅ | ✅ |
| `compute/aks-secure-baseline-pci` | ✅ | ✅ | ✅ | ✅ |
| `compute/aks-workload-identity` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/azure-batch` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/azure-batch-rendering` | ✅ | ✅ | ✅ | ✅ |
| `compute/azure-container-apps-jobs` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `compute/azure-container-instances` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/azure-cyclecloud` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `compute/azure-digital-twins` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/azure-hpc-cache` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `compute/azure-kubernetes-fleet` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `compute/azure-red-hat-openshift` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `compute/azure-spring-apps` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/azure-spring-apps-v2` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/azure-virtual-desktop` | ✅ | ✅ | ✅ | ✅ |
| `compute/azure-vmss-autoscale` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/batch-processing-azure-batch` | ✅ | ✅ | ✅ | ✅ |
| `compute/container-apps-dapr` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/container-apps-jobs` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/container-apps-microservices` | ✅ | ✅ | ✅ | ✅ |
| `compute/container-instances` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/functions-durable` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/functions-flex-consumption` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `compute/functions-premium-event-driven` | ✅ | ✅ | ✅ | ✅ |
| `compute/service-fabric-managed` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `compute/service-fabric-stateful` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `data/azure-cache-redis` | ✅ | ✅ | ✅ | ✅ |
| `data/azure-data-explorer` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `data/azure-data-factory` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `data/azure-databricks` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `data/azure-hdinsight` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `data/azure-purview` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `data/azure-synapse-analytics` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `data/cosmos-db-multi-region` | ✅ | ✅ | ✅ | ✅ |
| `data/cosmos-db-serverless` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `data/cosmos-db-synapse-link` | ✅ | ✅ | ✅ | ✅ |
| `data/data-factory-etl` | ✅ | ✅ | ✅ | ✅ |
| `data/data-lake-with-azure-data-lake-storage` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `data/databricks-delta-lake` | ✅ | ✅ | ✅ | ✅ |
| `data/databricks-modern-analytics` | ✅ | ✅ | ✅ | ✅ |
| `data/databricks-unity-catalog` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `data/etl-data-factory-synapse` | ✅ | ✅ | ✅ | ✅ |
| `data/event-hubs-capture` | ✅ | ✅ | ✅ | ✅ |
| `data/event-hubs-kafka` | ✅ | ✅ | ✅ | ✅ |
| `data/fabric-real-time-analytics` | ✅ | ✅ | ✅ | ✅ |
| `data/microsoft-fabric-analytics` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `data/purview-data-governance` | ✅ | ✅ | ✅ | ✅ |
| `data/real-time-analytics-stream-analytics` | ✅ | ✅ | ✅ | ✅ |
| `data/stream-analytics` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `data/stream-analytics-powerbi` | ✅ | ✅ | ✅ | ✅ |
| `data/synapse-analytics-end-to-end` | ✅ | ✅ | ✅ | ✅ |
| `data/synapse-link-cosmos` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `database/azure-cosmosdb-cassandra` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `database/azure-postgresql-geo-redundant` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `database/azure-sql-managed-instance-auto` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `database/cosmos-db-postgresql` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `database/cosmos-mongodb` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `database/managed-redis` | ✅ | ✅ | ✅ | ✅ |
| `database/mariadb` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `database/mysql-flexible-ha` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `database/mysql-flexible-server` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `database/postgresql-flexible-server` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `database/sql-elastic-pools` | ✅ | ✅ | ✅ | ✅ |
| `database/sql-hyperscale` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `database/sql-ledger` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `database/sql-managed-instance` | ✅ | ✅ | ✅ | ✅ |
| `devops/acr-premium` | ✅ | ✅ | ✅ | ✅ |
| `devops/acr-tasks` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/app-configuration-feature-flags` | ✅ | ✅ | ✅ | ✅ |
| `devops/azure-dashboard` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/azure-dev-box` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/azure-load-testing` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/azure-load-testing-new` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/azure-managed-grafana` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/azure-monitor-baseline` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/azure-monitor-logs` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/backup-disaster-recovery` | ✅ | ✅ | ✅ | ✅ |
| `devops/backup-recovery-vault` | ✅ | ✅ | ✅ | ✅ |
| `devops/chaos-studio` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/cicd-pipeline-azure-devops` | ✅ | ✅ | ✅ | ✅ |
| `devops/container-registry-geo-replication` | ✅ | ✅ | ✅ | ✅ |
| `devops/deployment-environments` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/devtest-labs` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/grafana-prometheus` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/image-builder` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/lab-services` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/managed-grafana` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `devops/monitor-alerts-action-groups` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/monitor-workbooks` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/service-health-alerts` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `devops/site-recovery` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `disaster-recovery/aks-cross-region` | ✅ | ✅ | ✅ | ✅ |
| `disaster-recovery/backup-vault` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `disaster-recovery/backup-vms` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `disaster-recovery/site-recovery` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `disaster-recovery/site-recovery-avs` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `disaster-recovery/sql-auto-failover` | ✅ | ✅ | ✅ | ✅ |
| `governance/azure-advisor` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `governance/azure-blueprints` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `governance/azure-lighthouse` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `governance/azure-policy-initiatives` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `governance/azure-tags-governance` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `governance/cost-management` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `governance/enterprise-scale-landing-zone` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `governance/management-groups` | ⚠️ | ❌ missing: Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification | ⚠️ none | ⚠️ none |
| `governance/policy-exemptions` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `governance/resource-graph` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `governance/sovereign-landing-zone` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `governance/waf-governance` | ✅ | ✅ | ✅ | ✅ |
| `hpc/cyclecloud-hpc` | ✅ | ✅ | ✅ | ✅ |
| `hpc/cyclecloud-slurm` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `hybrid/arc-data-services` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `hybrid/arc-enabled-kubernetes` | ✅ | ✅ | ✅ | ✅ |
| `hybrid/arc-enabled-sql` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `hybrid/arc-kubernetes` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `hybrid/arc-sql-server` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `hybrid/azure-migrate` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `hybrid/azure-stack-hci` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `hybrid/azure-vmware-solution` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `industry/azure-arc` | ⚠️ | ❌ missing: ManagedBy, CostCenter, DataClassification | ✅ | ⚠️ none |
| `industry/azure-digital-twins` | ✅ | ✅ | ✅ | ✅ |
| `industry/azure-maps` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `industry/azure-operator-nexus` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `industry/azure-orbital` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `industry/connected-factory-iiot` | ✅ | ✅ | ✅ | ✅ |
| `industry/finance-payment-fraud` | ✅ | ✅ | ✅ | ✅ |
| `industry/gaming-backend` | ⚠️ | ❌ missing: ManagedBy, CostCenter, DataClassification | ✅ | ✅ |
| `industry/healthcare-apis-fhir` | ✅ | ✅ | ✅ | ✅ |
| `industry/iot-central` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `industry/iot-hub-architecture` | ✅ | ✅ | ✅ | ✅ |
| `industry/iot-hub-dps` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `industry/retail-personalization` | ✅ | ✅ | ✅ | ✅ |
| `industry/sap-on-azure` | ✅ | ✅ | ✅ | ✅ |
| `industry/swift-on-azure` | ✅ | ✅ | ✅ | ✅ |
| `integration/api-gateway-application-gateway` | ✅ | ✅ | ✅ | ✅ |
| `integration/apim-consumption` | ✅ | ✅ | ✅ | ✅ |
| `integration/apim-developer-portal` | ✅ | ✅ | ✅ | ✅ |
| `integration/apim-event-grid-fanout` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `integration/azure-communication-services` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `integration/azure-event-grid` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `integration/azure-logic-apps-consumption` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `integration/azure-notification-hubs` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `integration/azure-service-bus-geo-dr` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `integration/communication-services` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `integration/data-share` | ✅ | ✅ | ✅ | ✅ |
| `integration/event-driven-architecture` | ✅ | ✅ | ✅ | ✅ |
| `integration/event-grid-driven` | ✅ | ✅ | ✅ | ✅ |
| `integration/event-grid-mqtt` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `integration/event-hubs-functions-performance` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `integration/event-hubs-schema-registry` | ✅ | ✅ | ✅ | ✅ |
| `integration/logic-apps-enterprise` | ✅ | ✅ | ✅ | ✅ |
| `integration/logic-apps-standard` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `integration/notification-hubs-mobile-push` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `integration/serverless-api` | ✅ | ✅ | ✅ | ✅ |
| `integration/service-bus-dlq` | ✅ | ✅ | ✅ | ✅ |
| `integration/service-bus-messaging` | ✅ | ✅ | ✅ | ✅ |
| `integration/service-bus-premium` | ✅ | ✅ | ✅ | ✅ |
| `networking/agic-aks` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `networking/apim-internal-vnet` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `networking/application-gateway-v2` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/azure-bastion` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/azure-firewall-manager` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/azure-private-dns-resolver` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/azure-route-server` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/azure-virtual-network-manager` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/ddos-protection` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `networking/dns-private-resolver` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/expressroute-vpn-failover` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/firewall-premium` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `networking/front-door-private-link` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `networking/front-door-waf` | ✅ | ✅ | ✅ | ✅ |
| `networking/hub-spoke-topology` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/load-balancer-internal` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/nat-gateway-secure-egress` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/network-watcher` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/private-dns-zones` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/private-endpoint-hub` | ✅ | ✅ | ✅ | ✅ |
| `networking/private-link-service` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/secure-hybrid-network` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `networking/traffic-manager` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `networking/virtual-wan-hub-spoke` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `networking/vpn-gateway` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `reliability/availability-zones` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `reliability/deployment-stamps` | ✅ | ✅ | ✅ | ✅ |
| `reliability/mission-critical-baseline` | ✅ | ✅ | ✅ | ✅ |
| `reliability/mission-critical-web` | ✅ | ✅ | ✅ | ✅ |
| `reliability/multi-region-active-active` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `security/azure-attestation` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/azure-confidential-computing` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `security/azure-ddos-ip-protection` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/azure-key-vault-advanced` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/azure-payment-hsm` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/azure-sentinel` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/azure-sentinel-siem` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `security/confidential-computing` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `security/defender-for-cloud` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `security/defender-for-containers` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `security/defender-for-iot` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/entra-external-id` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/entra-external-id-b2c` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `security/key-vault-managed-hsm` | ✅ | ✅ | ✅ | ✅ |
| `security/managed-identity-federation` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `security/microsoft-defender-for-cloud` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/pim` | ✅ | ✅ | ✅ | ✅ |
| `security/pim-conditional-access` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `security/policy-governance-landing-zone` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `security/zero-trust-access` | ✅ | ✅ | ✅ | ✅ |
| `security/zero-trust-network-firewall` | ✅ | ✅ | ✅ | ✅ |
| `storage/azure-backup-blobs` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `storage/azure-container-storage` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `storage/azure-elastic-san` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `storage/azure-file-sync` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `storage/azure-netapp-files` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `storage/azure-storage-account-secure` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `storage/managed-disks-zrs` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `storage/netapp-cross-region` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `storage/storage-lifecycle-mgmt` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `web/api-center` | ✅ | ✅ | ✅ | ✅ |
| `web/api-management-developer-portal` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `web/app-gateway-waf-v2` | ✅ | ✅ | ✅ | ✅ |
| `web/app-service-autoscale` | ⚠️ | ✅ | ✅ | ⚠️ none |
| `web/app-service-landing-zone` | ✅ | ✅ | ✅ | ✅ |
| `web/azure-app-service-environment` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `web/azure-front-door-cdn` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `web/azure-static-web-apps-api` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `web/azure-web-pubsub` | ✅ | ✅ | ✅ | ✅ |
| `web/basic-web-application` | ✅ | ✅ | ✅ | ✅ |
| `web/cdn-blob-static-site` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `web/multi-region-web-app` | ✅ | ✅ | ✅ | ✅ |
| `web/signalr-realtime` | ✅ | ✅ | ✅ | ✅ |
| `web/static-web-apps-cdn` | ⚠️ | ✅ | ⚠️ none | ✅ |
| `web/static-web-apps-hybrid` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |
| `web/static-website` | ⚠️ | ✅ | ⚠️ none | ⚠️ none |

---

## Gaps Detail

### Tag Gaps

| Pattern | Missing Tags |
|---|---|
| `compute/aks-baseline` | Workload, Owner, CostCenter, DataClassification |
| `governance/management-groups` | Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification |
| `industry/azure-arc` | ManagedBy, CostCenter, DataClassification |
| `industry/gaming-backend` | ManagedBy, CostCenter, DataClassification |

### No Managed Identity

- `ai-ml/azure-ai-foundry`
- `ai-ml/azure-bot-service`
- `ai-ml/azure-video-indexer`
- `compute/aks-fleet-manager`
- `compute/azure-container-apps-jobs`
- `compute/azure-cyclecloud`
- `compute/azure-hpc-cache`
- `compute/azure-kubernetes-fleet`
- `compute/azure-red-hat-openshift`
- `compute/service-fabric-managed`
- `compute/service-fabric-stateful`
- `data/azure-databricks`
- `data/azure-hdinsight`
- `data/data-lake-with-azure-data-lake-storage`
- `data/databricks-unity-catalog`
- `data/stream-analytics`
- `database/azure-cosmosdb-cassandra`
- `database/azure-postgresql-geo-redundant`
- `database/cosmos-db-postgresql`
- `database/mariadb`
- `database/mysql-flexible-ha`
- `database/mysql-flexible-server`
- `database/postgresql-flexible-server`
- `devops/azure-dashboard`
- `devops/azure-monitor-baseline`
- `devops/azure-monitor-logs`
- `devops/chaos-studio`
- `devops/devtest-labs`
- `devops/lab-services`
- `devops/monitor-alerts-action-groups`
- `devops/monitor-workbooks`
- `devops/service-health-alerts`
- `devops/site-recovery`
- `governance/azure-advisor`
- `governance/azure-blueprints`
- `governance/azure-lighthouse`
- `governance/azure-policy-initiatives`
- `governance/azure-tags-governance`
- `governance/cost-management`
- `governance/enterprise-scale-landing-zone`
- `governance/management-groups`
- `governance/policy-exemptions`
- `governance/resource-graph`
- `hybrid/arc-data-services`
- `hybrid/arc-kubernetes`
- `hybrid/arc-sql-server`
- `hybrid/azure-migrate`
- `hybrid/azure-vmware-solution`
- `industry/azure-operator-nexus`
- `industry/azure-orbital`
- `industry/iot-hub-dps`
- `integration/azure-communication-services`
- `integration/azure-event-grid`
- `integration/azure-notification-hubs`
- `integration/event-grid-mqtt`
- `integration/event-hubs-functions-performance`
- `integration/notification-hubs-mobile-push`
- `networking/application-gateway-v2`
- `networking/azure-bastion`
- `networking/azure-firewall-manager`
- `networking/azure-private-dns-resolver`
- `networking/azure-route-server`
- `networking/azure-virtual-network-manager`
- `networking/ddos-protection`
- `networking/dns-private-resolver`
- `networking/expressroute-vpn-failover`
- `networking/firewall-premium`
- `networking/front-door-private-link`
- `networking/hub-spoke-topology`
- `networking/load-balancer-internal`
- `networking/nat-gateway-secure-egress`
- `networking/network-watcher`
- `networking/private-dns-zones`
- `networking/private-link-service`
- `networking/secure-hybrid-network`
- `networking/virtual-wan-hub-spoke`
- `networking/vpn-gateway`
- `security/azure-attestation`
- `security/azure-ddos-ip-protection`
- `security/azure-key-vault-advanced`
- `security/azure-payment-hsm`
- `security/azure-sentinel`
- `security/defender-for-iot`
- `security/entra-external-id`
- `security/microsoft-defender-for-cloud`
- `security/pim-conditional-access`
- `security/policy-governance-landing-zone`
- `storage/azure-elastic-san`
- `storage/azure-netapp-files`
- `storage/managed-disks-zrs`
- `storage/netapp-cross-region`
- `storage/storage-lifecycle-mgmt`
- `web/azure-app-service-environment`
- `web/azure-front-door-cdn`
- `web/azure-static-web-apps-api`
- `web/cdn-blob-static-site`
- `web/static-web-apps-cdn`
- `web/static-web-apps-hybrid`
- `web/static-website`

### No Diagnostic Settings

- `ai-ml/azure-ai-foundry`
- `ai-ml/azure-applied-ai-services`
- `ai-ml/azure-bot-service`
- `ai-ml/azure-form-recognizer`
- `ai-ml/azure-machine-learning-studio`
- `ai-ml/azure-openai-embeddings`
- `ai-ml/azure-search`
- `ai-ml/azure-video-indexer`
- `compute/aks-fleet-manager`
- `compute/aks-workload-identity`
- `compute/azure-batch`
- `compute/azure-container-apps-jobs`
- `compute/azure-container-instances`
- `compute/azure-cyclecloud`
- `compute/azure-digital-twins`
- `compute/azure-hpc-cache`
- `compute/azure-kubernetes-fleet`
- `compute/azure-red-hat-openshift`
- `compute/azure-spring-apps`
- `compute/azure-spring-apps-v2`
- `compute/azure-vmss-autoscale`
- `compute/container-apps-dapr`
- `compute/container-apps-jobs`
- `compute/container-instances`
- `compute/functions-durable`
- `compute/functions-flex-consumption`
- `compute/service-fabric-managed`
- `compute/service-fabric-stateful`
- `data/azure-data-explorer`
- `data/azure-data-factory`
- `data/azure-databricks`
- `data/azure-hdinsight`
- `data/azure-purview`
- `data/azure-synapse-analytics`
- `data/cosmos-db-serverless`
- `data/databricks-unity-catalog`
- `data/microsoft-fabric-analytics`
- `data/stream-analytics`
- `data/synapse-link-cosmos`
- `database/azure-cosmosdb-cassandra`
- `database/azure-postgresql-geo-redundant`
- `database/azure-sql-managed-instance-auto`
- `database/cosmos-db-postgresql`
- `database/cosmos-mongodb`
- `database/mariadb`
- `database/mysql-flexible-ha`
- `database/sql-hyperscale`
- `database/sql-ledger`
- `devops/acr-tasks`
- `devops/azure-dashboard`
- `devops/azure-dev-box`
- `devops/azure-load-testing`
- `devops/azure-load-testing-new`
- `devops/azure-managed-grafana`
- `devops/azure-monitor-baseline`
- `devops/azure-monitor-logs`
- `devops/chaos-studio`
- `devops/deployment-environments`
- `devops/devtest-labs`
- `devops/grafana-prometheus`
- `devops/image-builder`
- `devops/lab-services`
- `devops/managed-grafana`
- `devops/monitor-alerts-action-groups`
- `devops/monitor-workbooks`
- `devops/service-health-alerts`
- `devops/site-recovery`
- `disaster-recovery/backup-vault`
- `disaster-recovery/backup-vms`
- `disaster-recovery/site-recovery`
- `disaster-recovery/site-recovery-avs`
- `governance/azure-advisor`
- `governance/azure-blueprints`
- `governance/azure-lighthouse`
- `governance/azure-policy-initiatives`
- `governance/azure-tags-governance`
- `governance/cost-management`
- `governance/management-groups`
- `governance/policy-exemptions`
- `governance/resource-graph`
- `governance/sovereign-landing-zone`
- `hpc/cyclecloud-slurm`
- `hybrid/arc-data-services`
- `hybrid/arc-enabled-sql`
- `hybrid/arc-kubernetes`
- `hybrid/arc-sql-server`
- `hybrid/azure-migrate`
- `hybrid/azure-stack-hci`
- `hybrid/azure-vmware-solution`
- `industry/azure-arc`
- `industry/azure-maps`
- `industry/azure-operator-nexus`
- `industry/azure-orbital`
- `industry/iot-central`
- `industry/iot-hub-dps`
- `integration/apim-event-grid-fanout`
- `integration/azure-communication-services`
- `integration/azure-event-grid`
- `integration/azure-logic-apps-consumption`
- `integration/azure-notification-hubs`
- `integration/azure-service-bus-geo-dr`
- `integration/communication-services`
- `integration/event-grid-mqtt`
- `integration/logic-apps-standard`
- `networking/agic-aks`
- `networking/apim-internal-vnet`
- `networking/application-gateway-v2`
- `networking/azure-bastion`
- `networking/azure-firewall-manager`
- `networking/azure-private-dns-resolver`
- `networking/azure-route-server`
- `networking/azure-virtual-network-manager`
- `networking/dns-private-resolver`
- `networking/expressroute-vpn-failover`
- `networking/hub-spoke-topology`
- `networking/load-balancer-internal`
- `networking/nat-gateway-secure-egress`
- `networking/network-watcher`
- `networking/private-dns-zones`
- `networking/private-link-service`
- `networking/traffic-manager`
- `networking/virtual-wan-hub-spoke`
- `networking/vpn-gateway`
- `reliability/availability-zones`
- `reliability/multi-region-active-active`
- `security/azure-attestation`
- `security/azure-confidential-computing`
- `security/azure-ddos-ip-protection`
- `security/azure-key-vault-advanced`
- `security/azure-payment-hsm`
- `security/azure-sentinel`
- `security/azure-sentinel-siem`
- `security/confidential-computing`
- `security/defender-for-cloud`
- `security/defender-for-containers`
- `security/defender-for-iot`
- `security/entra-external-id`
- `security/entra-external-id-b2c`
- `security/managed-identity-federation`
- `security/microsoft-defender-for-cloud`
- `security/policy-governance-landing-zone`
- `storage/azure-backup-blobs`
- `storage/azure-container-storage`
- `storage/azure-elastic-san`
- `storage/azure-file-sync`
- `storage/azure-netapp-files`
- `storage/azure-storage-account-secure`
- `storage/managed-disks-zrs`
- `storage/netapp-cross-region`
- `storage/storage-lifecycle-mgmt`
- `web/api-management-developer-portal`
- `web/app-service-autoscale`
- `web/azure-app-service-environment`
- `web/azure-front-door-cdn`
- `web/azure-static-web-apps-api`
- `web/cdn-blob-static-site`
- `web/static-web-apps-hybrid`
- `web/static-website`

---

_Generated by `scripts/caf-scan.ps1`. Re-run after any Terraform changes to refresh._
