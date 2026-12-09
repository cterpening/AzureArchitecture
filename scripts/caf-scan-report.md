# CAF Compliance Scan Report

**Generated:** 2026-12-09

**Patterns scanned:** 279

279 / 279 starters passed the applicable source checks.

This scan checks each starter's root Terraform module for tag keys, a managed identity declaration and a diagnostic setting. Resource-level tag coverage, target eligibility and operational telemetry require separate verification.

| Check | Declared | Reviewed exceptions | Missing |
|---|---:|---:|---:|
| All six CAF tag keys | 279 | 0 | 0 |
| Managed identity | 278 | 1 | 0 |
| Diagnostic setting | 247 | 32 | 0 |

## Per-pattern results

| Pattern | Tags | Managed identity | Diagnostic setting |
|---|---|---|---|
| `ai-ml/ai-content-safety` | Declared | Declared | Declared |
| `ai-ml/ai-document-intelligence` | Declared | Declared | Declared |
| `ai-ml/ai-foundry-llm-fine-tuning` | Declared | Declared | Declared |
| `ai-ml/ai-search-semantic` | Declared | Declared | Declared |
| `ai-ml/ai-search-vector-rag` | Declared | Declared | Declared |
| `ai-ml/aks-azure-ai-foundry` | Declared | Declared | Declared |
| `ai-ml/aml-batch-inference` | Declared | Declared | Declared |
| `ai-ml/azure-ai-foundry` | Declared | Declared | Declared |
| `ai-ml/azure-ai-foundry-agent-baseline` | Declared | Declared | Declared |
| `ai-ml/azure-ai-foundry-rag` | Declared | Declared | Declared |
| `ai-ml/azure-applied-ai-services` | Declared | Declared | Declared |
| `ai-ml/azure-bot-service` | Declared | Declared | Declared |
| `ai-ml/azure-form-recognizer` | Declared | Declared | Declared |
| `ai-ml/azure-machine-learning-studio` | Declared | Declared | Declared |
| `ai-ml/azure-openai-chat-baseline` | Declared | Declared | Declared |
| `ai-ml/azure-openai-embeddings` | Declared | Declared | Declared |
| `ai-ml/azure-search` | Declared | Declared | Declared |
| `ai-ml/azure-video-indexer` | Declared | Declared | Declared |
| `ai-ml/basic-foundry-chat` | Declared | Declared | Declared |
| `ai-ml/cognitive-services` | Declared | Declared | Declared |
| `ai-ml/document-intelligence-pipeline` | Declared | Declared | Declared |
| `ai-ml/mlops-v2` | Declared | Declared | Declared |
| `ai-ml/multimodal-vision-language` | Declared | Declared | Declared |
| `ai-ml/openai-apim-gateway` | Declared | Declared | Declared |
| `ai-ml/openai-assistants` | Declared | Declared | Declared |
| `ai-ml/openai-batch` | Declared | Declared | Declared |
| `ai-ml/responsible-ai-dashboard` | Declared | Declared | Declared |
| `compute/aks-baseline` | Declared | Declared | Declared |
| `compute/aks-dapr-microservices` | Declared | Declared | Declared |
| `compute/aks-fleet-manager` | Declared | Declared | Declared |
| `compute/aks-keda-autoscaling` | Declared | Declared | Declared |
| `compute/aks-microservices-service-mesh` | Declared | Declared | Declared |
| `compute/aks-secure-baseline-pci` | Declared | Declared | Declared |
| `compute/aks-workload-identity` | Declared | Declared | Declared |
| `compute/azure-batch` | Declared | Declared | Declared |
| `compute/azure-batch-rendering` | Declared | Declared | Declared |
| `compute/azure-container-apps-jobs` | Declared | Declared | Declared |
| `compute/azure-container-instances` | Declared | Declared | Declared |
| `compute/azure-cyclecloud` | Declared | Declared | Declared |
| `compute/azure-digital-twins` | Declared | Declared | Declared |
| `compute/azure-hpc-cache` | Declared | Declared | Declared |
| `compute/azure-kubernetes-fleet` | Declared | Declared | Reviewed exception |
| `compute/azure-red-hat-openshift` | Declared | Declared | Declared |
| `compute/azure-spring-apps` | Declared | Declared | Declared |
| `compute/azure-spring-apps-v2` | Declared | Declared | Declared |
| `compute/azure-virtual-desktop` | Declared | Declared | Declared |
| `compute/azure-vmss-autoscale` | Declared | Declared | Declared |
| `compute/batch-processing-azure-batch` | Declared | Declared | Declared |
| `compute/container-apps-dapr` | Declared | Declared | Declared |
| `compute/container-apps-jobs` | Declared | Declared | Declared |
| `compute/container-apps-microservices` | Declared | Declared | Declared |
| `compute/container-instances` | Declared | Declared | Declared |
| `compute/functions-durable` | Declared | Declared | Declared |
| `compute/functions-flex-consumption` | Declared | Declared | Declared |
| `compute/functions-premium-event-driven` | Declared | Declared | Declared |
| `compute/quantum-classical-integration` | Declared | Declared | Declared |
| `compute/service-fabric-managed` | Declared | Declared | Reviewed exception |
| `compute/service-fabric-stateful` | Declared | Declared | Declared |
| `data/azure-cache-redis` | Declared | Declared | Declared |
| `data/azure-data-explorer` | Declared | Declared | Declared |
| `data/azure-data-factory` | Declared | Declared | Declared |
| `data/azure-databricks` | Declared | Declared | Declared |
| `data/azure-hdinsight` | Declared | Declared | Declared |
| `data/azure-purview` | Declared | Declared | Declared |
| `data/azure-synapse-analytics` | Declared | Declared | Declared |
| `data/cosmos-db-multi-region` | Declared | Declared | Declared |
| `data/cosmos-db-serverless` | Declared | Declared | Declared |
| `data/cosmos-db-synapse-link` | Declared | Declared | Declared |
| `data/data-factory-etl` | Declared | Declared | Declared |
| `data/data-lake-with-azure-data-lake-storage` | Declared | Declared | Declared |
| `data/databricks-delta-lake` | Declared | Declared | Declared |
| `data/databricks-modern-analytics` | Declared | Declared | Declared |
| `data/databricks-unity-catalog` | Declared | Declared | Declared |
| `data/etl-data-factory-synapse` | Declared | Declared | Declared |
| `data/event-hubs-capture` | Declared | Declared | Declared |
| `data/event-hubs-kafka` | Declared | Declared | Declared |
| `data/fabric-real-time-analytics` | Declared | Declared | Declared |
| `data/microsoft-fabric-analytics` | Declared | Declared | Declared |
| `data/purview-data-governance` | Declared | Declared | Declared |
| `data/real-time-analytics-stream-analytics` | Declared | Declared | Declared |
| `data/stream-analytics` | Declared | Declared | Declared |
| `data/stream-analytics-powerbi` | Declared | Declared | Declared |
| `data/synapse-analytics-end-to-end` | Declared | Declared | Declared |
| `data/synapse-link-cosmos` | Declared | Declared | Declared |
| `database/azure-cosmosdb-cassandra` | Declared | Declared | Declared |
| `database/azure-postgresql-geo-redundant` | Declared | Declared | Declared |
| `database/azure-sql-managed-instance-auto` | Declared | Declared | Declared |
| `database/cache-aside-redis-postgresql` | Declared | Declared | Declared |
| `database/cosmos-db-postgresql` | Declared | Declared | Declared |
| `database/cosmos-mongodb` | Declared | Declared | Declared |
| `database/event-driven-redis-cosmos` | Declared | Declared | Declared |
| `database/managed-redis` | Declared | Declared | Declared |
| `database/mariadb` | Declared | Declared | Declared |
| `database/mysql-flexible-ha` | Declared | Declared | Declared |
| `database/mysql-flexible-server` | Declared | Declared | Declared |
| `database/postgresql-flexible-server` | Declared | Declared | Declared |
| `database/sql-database-security-module` | Declared | Declared | Declared |
| `database/sql-elastic-pools` | Declared | Declared | Declared |
| `database/sql-hyperscale` | Declared | Declared | Declared |
| `database/sql-ledger` | Declared | Declared | Declared |
| `database/sql-managed-instance` | Declared | Declared | Declared |
| `database/write-through-redis-sql` | Declared | Declared | Declared |
| `devops/acr-premium` | Declared | Declared | Declared |
| `devops/acr-tasks` | Declared | Declared | Declared |
| `devops/app-configuration-feature-flags` | Declared | Declared | Declared |
| `devops/azure-dashboard` | Declared | Declared | Reviewed exception |
| `devops/azure-dev-box` | Declared | Declared | Declared |
| `devops/azure-load-testing` | Declared | Declared | Declared |
| `devops/azure-load-testing-new` | Declared | Declared | Declared |
| `devops/azure-managed-grafana` | Declared | Declared | Declared |
| `devops/azure-monitor-baseline` | Declared | Declared | Declared |
| `devops/azure-monitor-logs` | Declared | Declared | Declared |
| `devops/backup-disaster-recovery` | Declared | Declared | Declared |
| `devops/backup-recovery-vault` | Declared | Declared | Declared |
| `devops/chaos-studio` | Declared | Declared | Declared |
| `devops/cicd-pipeline-azure-devops` | Declared | Declared | Declared |
| `devops/container-registry-geo-replication` | Declared | Declared | Declared |
| `devops/deployment-environments` | Declared | Declared | Declared |
| `devops/devtest-labs` | Declared | Declared | Declared |
| `devops/grafana-prometheus` | Declared | Declared | Declared |
| `devops/image-builder` | Declared | Declared | Reviewed exception |
| `devops/lab-services` | Declared | Declared | Declared |
| `devops/managed-grafana` | Declared | Declared | Declared |
| `devops/monitor-alerts-action-groups` | Declared | Declared | Reviewed exception |
| `devops/monitor-workbooks` | Declared | Declared | Reviewed exception |
| `devops/service-health-alerts` | Declared | Declared | Reviewed exception |
| `devops/site-recovery` | Declared | Declared | Declared |
| `disaster-recovery/aks-cross-region` | Declared | Declared | Declared |
| `disaster-recovery/backup-policy-vms` | Declared | Declared | Declared |
| `disaster-recovery/backup-vault` | Declared | Declared | Declared |
| `disaster-recovery/backup-vms` | Declared | Declared | Declared |
| `disaster-recovery/site-recovery` | Declared | Declared | Declared |
| `disaster-recovery/site-recovery-avs` | Declared | Declared | Declared |
| `disaster-recovery/sql-auto-failover` | Declared | Declared | Declared |
| `governance/azure-advisor` | Declared | Declared | Reviewed exception |
| `governance/azure-blueprints` | Declared | Declared | Reviewed exception |
| `governance/azure-lighthouse` | Declared | Declared | Reviewed exception |
| `governance/azure-policy-initiatives` | Declared | Declared | Reviewed exception |
| `governance/azure-sandbox` | Declared | Declared | Declared |
| `governance/azure-tags-governance` | Declared | Declared | Reviewed exception |
| `governance/cost-management` | Declared | Declared | Reviewed exception |
| `governance/enterprise-scale-landing-zone` | Declared | Declared | Declared |
| `governance/management-groups` | Declared | Declared | Declared |
| `governance/policy-exemptions` | Declared | Declared | Reviewed exception |
| `governance/resource-graph` | Declared | Declared | Reviewed exception |
| `governance/sovereign-landing-zone` | Declared | Declared | Declared |
| `governance/waf-governance` | Declared | Declared | Declared |
| `hpc/cyclecloud-hpc` | Declared | Declared | Declared |
| `hpc/cyclecloud-slurm` | Declared | Declared | Declared |
| `hybrid/arc-data-services` | Declared | Declared | Reviewed exception |
| `hybrid/arc-enabled-kubernetes` | Declared | Declared | Declared |
| `hybrid/arc-enabled-sql` | Declared | Declared | Declared |
| `hybrid/arc-kubernetes` | Declared | Declared | Reviewed exception |
| `hybrid/arc-sql-server` | Declared | Declared | Reviewed exception |
| `hybrid/azure-migrate` | Declared | Declared | Declared |
| `hybrid/azure-stack-hci` | Declared | Declared | Declared |
| `hybrid/azure-vmware-solution` | Declared | Declared | Declared |
| `industry/azure-arc` | Declared | Declared | Declared |
| `industry/azure-digital-twins` | Declared | Declared | Declared |
| `industry/azure-maps` | Declared | Declared | Declared |
| `industry/azure-operator-nexus` | Declared | Declared | Declared |
| `industry/azure-orbital` | Declared | Declared | Declared |
| `industry/connected-factory-iiot` | Declared | Declared | Declared |
| `industry/finance-payment-fraud` | Declared | Declared | Declared |
| `industry/gaming-backend` | Declared | Declared | Declared |
| `industry/healthcare-apis-fhir` | Declared | Declared | Declared |
| `industry/iot-central` | Declared | Declared | Declared |
| `industry/iot-hub-architecture` | Declared | Declared | Declared |
| `industry/iot-hub-dps` | Declared | Declared | Declared |
| `industry/retail-personalization` | Declared | Declared | Declared |
| `industry/sap-on-azure` | Declared | Declared | Declared |
| `industry/swift-on-azure` | Declared | Declared | Declared |
| `integration/api-gateway-application-gateway` | Declared | Declared | Declared |
| `integration/apim-consumption` | Declared | Declared | Declared |
| `integration/apim-developer-portal` | Declared | Declared | Declared |
| `integration/apim-event-grid-fanout` | Declared | Declared | Declared |
| `integration/azure-communication-services` | Declared | Declared | Declared |
| `integration/azure-event-grid` | Declared | Declared | Declared |
| `integration/azure-logic-apps-consumption` | Declared | Declared | Declared |
| `integration/azure-notification-hubs` | Declared | Declared | Declared |
| `integration/azure-service-bus-geo-dr` | Declared | Declared | Declared |
| `integration/communication-services` | Declared | Declared | Declared |
| `integration/data-share` | Declared | Declared | Declared |
| `integration/event-driven-architecture` | Declared | Declared | Declared |
| `integration/event-grid-driven` | Declared | Declared | Declared |
| `integration/event-grid-mqtt` | Declared | Declared | Declared |
| `integration/event-hubs-functions-performance` | Declared | Declared | Declared |
| `integration/event-hubs-schema-registry` | Declared | Declared | Declared |
| `integration/logic-apps-enterprise` | Declared | Declared | Declared |
| `integration/logic-apps-standard` | Declared | Declared | Declared |
| `integration/notification-hubs-mobile-push` | Declared | Declared | Declared |
| `integration/serverless-api` | Declared | Declared | Declared |
| `integration/service-bus-dlq` | Declared | Declared | Declared |
| `integration/service-bus-messaging` | Declared | Declared | Declared |
| `integration/service-bus-premium` | Declared | Declared | Declared |
| `networking/agic-aks` | Declared | Declared | Declared |
| `networking/apim-internal-vnet` | Declared | Declared | Declared |
| `networking/application-gateway-v2` | Declared | Declared | Declared |
| `networking/azure-bastion` | Declared | Declared | Declared |
| `networking/azure-firewall-manager` | Declared | Declared | Reviewed exception |
| `networking/azure-private-dns-resolver` | Declared | Declared | Reviewed exception |
| `networking/azure-route-server` | Declared | Declared | Reviewed exception |
| `networking/azure-virtual-network-manager` | Declared | Declared | Declared |
| `networking/ddos-protection` | Declared | Declared | Declared |
| `networking/dns-private-resolver` | Declared | Declared | Reviewed exception |
| `networking/expressroute-vpn-coexist` | Declared | Declared | Declared |
| `networking/expressroute-vpn-failover` | Declared | Declared | Declared |
| `networking/firewall-premium` | Declared | Declared | Declared |
| `networking/front-door-private-link` | Declared | Declared | Declared |
| `networking/front-door-waf` | Declared | Declared | Declared |
| `networking/hub-spoke-topology` | Declared | Declared | Declared |
| `networking/ipv6-dual-stack` | Declared | Declared | Declared |
| `networking/load-balancer-internal` | Declared | Declared | Declared |
| `networking/nat-gateway-secure-egress` | Declared | Declared | Declared |
| `networking/network-security-module` | Declared | Reviewed exception | Declared |
| `networking/network-watcher` | Declared | Declared | Reviewed exception |
| `networking/private-dns-zones` | Declared | Declared | Reviewed exception |
| `networking/private-endpoint-hub` | Declared | Declared | Declared |
| `networking/private-link-service` | Declared | Declared | Declared |
| `networking/secure-hybrid-network` | Declared | Declared | Declared |
| `networking/traffic-manager` | Declared | Declared | Declared |
| `networking/virtual-wan` | Declared | Declared | Declared |
| `networking/virtual-wan-hub-spoke` | Declared | Declared | Reviewed exception |
| `networking/vpn-gateway` | Declared | Declared | Declared |
| `reliability/availability-zones` | Declared | Declared | Declared |
| `reliability/deployment-stamps` | Declared | Declared | Declared |
| `reliability/health-endpoint-monitoring` | Declared | Declared | Declared |
| `reliability/mission-critical-baseline` | Declared | Declared | Declared |
| `reliability/mission-critical-web` | Declared | Declared | Declared |
| `reliability/multi-region-active-active` | Declared | Declared | Declared |
| `security/azure-attestation` | Declared | Declared | Declared |
| `security/azure-confidential-computing` | Declared | Declared | Declared |
| `security/azure-ddos-ip-protection` | Declared | Declared | Declared |
| `security/azure-key-vault-advanced` | Declared | Declared | Declared |
| `security/azure-payment-hsm` | Declared | Declared | Reviewed exception |
| `security/azure-sentinel` | Declared | Declared | Declared |
| `security/azure-sentinel-siem` | Declared | Declared | Declared |
| `security/confidential-computing` | Declared | Declared | Declared |
| `security/defender-for-cloud` | Declared | Declared | Reviewed exception |
| `security/defender-for-containers` | Declared | Declared | Declared |
| `security/defender-for-iot` | Declared | Declared | Declared |
| `security/entra-external-id` | Declared | Declared | Reviewed exception |
| `security/entra-external-id-b2c` | Declared | Declared | Declared |
| `security/key-vault-managed-hsm` | Declared | Declared | Declared |
| `security/managed-identity-federation` | Declared | Declared | Reviewed exception |
| `security/microsoft-defender-for-cloud` | Declared | Declared | Reviewed exception |
| `security/pim` | Declared | Declared | Declared |
| `security/pim-conditional-access` | Declared | Declared | Declared |
| `security/policy-governance-landing-zone` | Declared | Declared | Reviewed exception |
| `security/zero-trust-access` | Declared | Declared | Declared |
| `security/zero-trust-network-firewall` | Declared | Declared | Declared |
| `storage/azure-backup-blobs` | Declared | Declared | Declared |
| `storage/azure-container-storage` | Declared | Declared | Declared |
| `storage/azure-elastic-san` | Declared | Declared | Declared |
| `storage/azure-file-sync` | Declared | Declared | Declared |
| `storage/azure-netapp-files` | Declared | Declared | Declared |
| `storage/azure-storage-account-secure` | Declared | Declared | Declared |
| `storage/managed-disks-zrs` | Declared | Declared | Reviewed exception |
| `storage/netapp-cross-region` | Declared | Declared | Declared |
| `storage/storage-lifecycle-mgmt` | Declared | Declared | Declared |
| `web/api-center` | Declared | Declared | Declared |
| `web/api-management-developer-portal` | Declared | Declared | Declared |
| `web/app-gateway-waf-v2` | Declared | Declared | Declared |
| `web/app-service-autoscale` | Declared | Declared | Declared |
| `web/app-service-landing-zone` | Declared | Declared | Declared |
| `web/azure-app-service-environment` | Declared | Declared | Declared |
| `web/azure-front-door-cdn` | Declared | Declared | Declared |
| `web/azure-static-web-apps-api` | Declared | Declared | Declared |
| `web/azure-web-pubsub` | Declared | Declared | Declared |
| `web/basic-web-application` | Declared | Declared | Declared |
| `web/cdn-blob-static-site` | Declared | Declared | Declared |
| `web/moodle-netapp-files` | Declared | Declared | Declared |
| `web/multi-region-web-app` | Declared | Declared | Declared |
| `web/signalr-realtime` | Declared | Declared | Declared |
| `web/static-web-apps-cdn` | Declared | Declared | Declared |
| `web/static-web-apps-hybrid` | Declared | Declared | Declared |
| `web/static-website` | Declared | Declared | Declared |
| `web/wordpress-aks` | Declared | Declared | Declared |
| `web/wordpress-app-service` | Declared | Declared | Declared |

## Reviewed identity exception

The network security module manages a VNet, security groups, diagnostic settings and optional existing flow logs. These resource types have no workload identity. Adding a resource type or child module reopens the check.

## Reviewed diagnostic exceptions

These decisions concern the primary workload in each starter. See Microsoft's [resource log index](https://learn.microsoft.com/azure/azure-monitor/reference/logs-index) and [metric index](https://learn.microsoft.com/azure/azure-monitor/reference/metrics-index).

- `compute/azure-kubernetes-fleet` — This fleet has no hub cluster. The documented Kubernetes and hub agent log categories require a hub. Management operations appear in the subscription activity log. [Microsoft Learn](https://learn.microsoft.com/azure/kubernetes-fleet/concepts-choosing-fleet)
- `compute/service-fabric-managed` — Service Fabric cluster events and performance counters require node-level collection. Azure Monitor does not collect cluster resource logs or platform metrics. [Microsoft Learn](https://learn.microsoft.com/azure/service-fabric/monitor-service-fabric-reference)
- `devops/azure-dashboard` — The Portal dashboard is Microsoft.Portal/dashboards. The resource-log index lists Microsoft.Dashboard/dashboards under a different provider.
- `devops/image-builder` — Image Builder writes customization and validation logs to its staging storage account. [Microsoft Learn](https://learn.microsoft.com/azure/virtual-machines/linux/image-builder-troubleshoot)
- `devops/monitor-alerts-action-groups` — The starter configures action groups and alert rules. These Azure Monitor control-plane objects have no listed resource log or exportable metric.
- `devops/monitor-workbooks` — The deployed workbook is a visualization definition. The indexes do not list Microsoft.Insights/workbooks.
- `devops/service-health-alerts` — The action group and alert rules consume Service Health activity-log events. The indexes do not list resource logs or exportable metrics for those objects.
- `governance/azure-advisor` — An activity-log alert and an action group deliver Advisor notifications. Neither object has a listed resource log or exportable metric.
- `governance/azure-blueprints` — The ARM deployment returns metadata and has an empty resources array. There is no blueprint assignment to monitor.
- `governance/azure-lighthouse` — Delegated management activity is visible in the customer subscription activity log. The registration definition has no listed resource-log category or exportable metric. [Microsoft Learn](https://learn.microsoft.com/azure/lighthouse/how-to/view-service-provider-activity)
- `governance/azure-policy-initiatives` — Policy definitions and initiatives have no listed resource-log category or exportable metric. Azure Policy operations are available in the activity log. [Microsoft Learn](https://learn.microsoft.com/azure/azure-monitor/platform/activity-log-schema)
- `governance/azure-tags-governance` — The starter configures Azure Policy. The indexes do not list resource logs or exportable metrics for these policy definitions and assignments.
- `governance/cost-management` — The resource-group budget has no listed resource log or exportable metric.
- `governance/policy-exemptions` — Policy assignments and exemptions have no listed resource log or exportable metric.
- `governance/resource-graph` — The ARM deployment creates a shared query. The indexes do not list Microsoft.ResourceGraph/queries.
- `hybrid/arc-data-services` — Microsoft.AzureArcData/dataControllers has no listed resource log or exportable metric. Arc data services has a separate log upload integration. [Microsoft Learn](https://learn.microsoft.com/azure/azure-arc/data/upload-logs)
- `hybrid/arc-kubernetes` — The ARM deployment returns connection information and has an empty resources array. The starter does not register a connected cluster.
- `hybrid/arc-sql-server` — The ARM deployment returns instance metadata and has an empty resources array. Arc SQL Server registration is external.
- `networking/azure-firewall-manager` — The starter creates a firewall policy. Azure Firewall traffic logs are emitted by a separately deployed firewall.
- `networking/azure-private-dns-resolver` — DNS query logging is configured on a DNS resolver policy. The resolver platform metrics have no diagnostic-settings export. [Microsoft Learn](https://learn.microsoft.com/azure/dns/dns-security-policy)
- `networking/azure-route-server` — Route Server exposes BGP route and peer metrics through Azure Monitor. The virtual hub metrics have no diagnostic-settings export. [Microsoft Learn](https://learn.microsoft.com/azure/route-server/monitor-route-server)
- `networking/dns-private-resolver` — DNS query logging requires a resolver policy. The split-DNS option adds public and private records and a zone link. Private-zone capacity and query-volume metrics have no diagnostic-settings export. [Microsoft Learn](https://learn.microsoft.com/en-us/azure/dns/monitor-dns-reference)
- `networking/network-watcher` — The starter declares a flow-log resource for the regional watcher. The listed connection-monitor metrics apply to a separate child resource. [Microsoft Learn](https://learn.microsoft.com/azure/network-watcher/vnet-flow-logs-overview)
- `networking/private-dns-zones` — The Private DNS zone has no listed resource logs and its platform metrics do not support diagnostic-settings export. [Microsoft Learn](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-network-privatednszones-metrics)
- `networking/virtual-wan-hub-spoke` — This topology provisions the WAN, hub and spoke connections. Virtual WAN diagnostic logging applies to gateway or firewall resources outside this starter. [Microsoft Learn](https://learn.microsoft.com/azure/virtual-wan/monitor-virtual-wan)
- `security/azure-payment-hsm` — The template provisions a dedicatedHSMs resource. The paymentHsmClusters resource-log categories apply to a different resource type.
- `security/defender-for-cloud` — The starter configures subscription-level Defender plans. Defender exports alerts and recommendations through continuous export. [Microsoft Learn](https://learn.microsoft.com/azure/defender-for-cloud/continuous-export)
- `security/entra-external-id` — Azure AD B2C log export is configured in the B2C tenant, with delegated access to the workspace subscription. The billing directory resource is not the tenant diagnostic endpoint. [Microsoft Learn](https://learn.microsoft.com/azure/active-directory-b2c/azure-monitor)
- `security/managed-identity-federation` — Managed identity sign-ins are available in Microsoft Entra sign-in logs. The user-assigned identity has no listed resource-log category or exportable metric. [Microsoft Learn](https://learn.microsoft.com/entra/identity/monitoring-health/concept-managed-identity-sign-ins)
- `security/microsoft-defender-for-cloud` — The starter configures Defender contact and workspace settings. Defender exports alerts and recommendations through continuous export. [Microsoft Learn](https://learn.microsoft.com/azure/defender-for-cloud/continuous-export)
- `security/policy-governance-landing-zone` — Policy definitions, initiatives and assignments have no listed resource logs or exportable metrics.
- `storage/managed-disks-zrs` — Managed disks have no listed resource logs and their platform metrics do not support diagnostic-settings export. [Microsoft Learn](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-compute-disks-metrics)
