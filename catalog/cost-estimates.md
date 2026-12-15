# Azure architecture cost comparison

[Azure Pricing Calculator checks](../scripts/cost-estimates/VALIDATION.md) · [Coverage by size](cost-validation.csv) · [Remaining comparisons](cost-calculator-backlog.csv) · [Input review](cost-input-review.csv) · [Estimating before deployment](../scripts/cost-estimates/EVIDENCE.md)

USD retail · 2026-12-13 · [Download the comparison CSV](cost-estimates.csv) · [Retail rates](cost-rates.csv) · [Method and reproduction](../scripts/cost-estimates/README.md)

[Excel comparison](cost-estimates.xlsx) · [Missing inputs by case](cost-blockers.md) · [S/M/L/XL estimates](cost-scenarios.csv) · [Sizing and traffic guide](../scripts/cost-estimates/SIZING.md) · [Private quotes](../scripts/cost-estimates/SUPPLEMENTAL.md)

**Read each row as a separate deployment.** Open its linked breakdown before comparing costs. A partial subtotal excludes unpriced components. A blank or dash means no supported amount was established. Companions can depend on their parent. Shared billing allowances and overlapping infrastructure make a sum of this table misleading.

| Deployment type | Partial | Blocked | Total |
|---|---:|---:|---:|
| Starter | 278 | 1 | 279 |
| Companion | 36 | 21 | 57 |

**67 cases cover only log ingestion or secret operations.** A low subtotal for one of these cases says little about the cost of running the workload. The CSV separates priced capacity from the subtotal including examples. Both figures describe the same deployment.

## Estimating usage

- **Time and scale.** One year is 365 days or 8,760 hours. An average month is 730 hours. Verify how many instances stay provisioned and the hours at each scale level. Annual amounts use unrounded monthly charges times 12. Daily amounts divide the annual figure by 365.
- **Logs.** A workspace example uses 10 GB monthly across linked telemetry sources, including any Application Insights ingestion once. Check [billable usage](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/analyze-usage) and allocate the [5 GB monthly Azure Monitor allowance](https://azure.microsoft.com/en-us/pricing/details/monitor/) once per billing account. Add retained GB-months beyond included retention. Sentinel analysis has its own assumptions.
- **Storage.** Example storage rows typically assume 10 GB and 10,000 writes per account monthly. Use average occupied GB, measured operations by type, retrieval, retention, snapshots and replication. Check whether an existing account already incurs part of the charge.
- **Traffic.** For each route multiply daily deliveries by mean delivered bytes and by 365/12, then divide by one billion for decimal GB per average month. For a 100 kB response, 25,000, 100,000, 400,000 and 1 million deliveries per day imply about 76.0, 304.2, 1,216.7 and 3,041.7 GB respectively. Validate destinations, cache hits and [transfer pricing](https://azure.microsoft.com/en-us/pricing/details/bandwidth/). A request can traverse multiple separately metered hops. Only explicitly listed traffic is priced.
- **Requests and AI.** Use executions times average resource duration or input and output tokens per request. Example model rows use uncached regional token rates. Verify [model versions and availability](../ai-ml/MODEL_INVENTORY.md). Token quotas do not measure consumption.
- **Shared services.** Reconcile DNS zone tiers, Service Bus base charges, logging and other free allowances across actual subscriptions and accounts. Confirm applicable discounts and taxes separately.

An asterisk after the region identifies a Terraform test fixture. Confirm its values before using the estimate. Zone-only prices use the stated billing zone. The [SignalR pilot](../web/signalr-realtime/examples/cost-estimate/README.md) retains its own rate file from 2026-12-13.

## Starter estimates

| Use case | Regions | Status | Priced scope | Day | Month | Year |
|---|---|---|---|---:|---:|---:|
| [ai-ml/ai-content-safety](../ai-ml/ai-content-safety/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.88 | $26.62 | $319.44 |
| [ai-ml/ai-document-intelligence](../ai-ml/ai-document-intelligence/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.06 | $168.77 |
| [ai-ml/ai-foundry-llm-fine-tuning](../ai-ml/ai-foundry-llm-fine-tuning/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.63 | $19.08 | $228.98 |
| [ai-ml/ai-search-semantic](../ai-ml/ai-search-semantic/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $8.53 | $259.31 | $3,111.77 |
| [ai-ml/ai-search-vector-rag](../ai-ml/ai-search-vector-rag/examples/cost-estimate/README.md) | eastus, eastus2 | Partial | Capacity + examples | $8.71 | $264.99 | $3,179.84 |
| [ai-ml/aks-azure-ai-foundry](../ai-ml/aks-azure-ai-foundry/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $21.47 | $652.94 | $7,835.27 |
| [ai-ml/aml-batch-inference](../ai-ml/aml-batch-inference/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.63 | $19.08 | $228.98 |
| [ai-ml/azure-ai-foundry](../ai-ml/azure-ai-foundry/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.06 | $168.77 |
| [ai-ml/azure-ai-foundry-agent-baseline](../ai-ml/azure-ai-foundry-agent-baseline/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $3.01 | $91.49 | $1,097.89 |
| [ai-ml/azure-ai-foundry-rag](../ai-ml/azure-ai-foundry-rag/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $8.64 | $262.71 | $3,152.53 |
| [ai-ml/azure-applied-ai-services](../ai-ml/azure-applied-ai-services/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.52 | $15.80 | $189.60 |
| [ai-ml/azure-bot-service](../ai-ml/azure-bot-service/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [ai-ml/azure-form-recognizer](../ai-ml/azure-form-recognizer/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [ai-ml/azure-machine-learning-studio](../ai-ml/azure-machine-learning-studio/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.06 | $168.77 |
| [ai-ml/azure-openai-chat-baseline](../ai-ml/azure-openai-chat-baseline/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $12.37 | $376.36 | $4,516.33 |
| [ai-ml/azure-openai-embeddings](../ai-ml/azure-openai-embeddings/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.47 | $14.18 | $170.12 |
| [ai-ml/azure-search](../ai-ml/azure-search/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $8.52 | $259.08 | $3,108.96 |
| [ai-ml/azure-video-indexer](../ai-ml/azure-video-indexer/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [ai-ml/basic-foundry-chat](../ai-ml/basic-foundry-chat/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $3.04 | $92.60 | $1,111.17 |
| [ai-ml/cognitive-services](../ai-ml/cognitive-services/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [ai-ml/document-intelligence-pipeline](../ai-ml/document-intelligence-pipeline/examples/cost-estimate/README.md) | eastus, eastus2 | Partial | Capacity + examples | $8.71 | $264.84 | $3,178.13 |
| [ai-ml/mlops-v2](../ai-ml/mlops-v2/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.13 | $34.29 | $411.48 |
| [ai-ml/multimodal-vision-language](../ai-ml/multimodal-vision-language/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.07 | $63.10 | $757.18 |
| [ai-ml/openai-apim-gateway](../ai-ml/openai-apim-gateway/examples/cost-estimate/README.md) | eastus, eastus2 | Partial | Capacity + examples | $2.21 | $67.36 | $808.37 |
| [ai-ml/openai-assistants](../ai-ml/openai-assistants/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.65 | $19.68 | $236.12 |
| [ai-ml/openai-batch](../ai-ml/openai-batch/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [ai-ml/responsible-ai-dashboard](../ai-ml/responsible-ai-dashboard/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.13 | $34.34 | $412.08 |
| [compute/aks-baseline](../compute/aks-baseline/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $31.89 | $969.94 | $11,639.23 |
| [compute/aks-dapr-microservices](../compute/aks-dapr-microservices/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $16.00 | $486.80 | $5,841.57 |
| [compute/aks-fleet-manager](../compute/aks-fleet-manager/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.85 | $86.80 | $1,041.60 |
| [compute/aks-keda-autoscaling](../compute/aks-keda-autoscaling/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $20.60 | $626.69 | $7,520.30 |
| [compute/aks-microservices-service-mesh](../compute/aks-microservices-service-mesh/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $11.98 | $364.44 | $4,373.31 |
| [compute/aks-secure-baseline-pci](../compute/aks-secure-baseline-pci/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $50.72 | $1,542.66 | $18,511.95 |
| [compute/aks-workload-identity](../compute/aks-workload-identity/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.78 | $175.89 | $2,110.68 |
| [compute/azure-batch](../compute/azure-batch/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [compute/azure-batch-rendering](../compute/azure-batch-rendering/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $9.68 | $294.38 | $3,532.61 |
| [compute/azure-container-apps-jobs](../compute/azure-container-apps-jobs/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.48 | $14.70 | $176.40 |
| [compute/azure-container-instances](../compute/azure-container-instances/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $1.59 | $48.24 | $578.85 |
| [compute/azure-cyclecloud](../compute/azure-cyclecloud/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [compute/azure-digital-twins](../compute/azure-digital-twins/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.17 | $35.70 | $428.40 |
| [compute/azure-hpc-cache](../compute/azure-hpc-cache/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [compute/azure-kubernetes-fleet](../compute/azure-kubernetes-fleet/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [compute/azure-red-hat-openshift](../compute/azure-red-hat-openshift/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $54.05 | $1,643.88 | $19,726.56 |
| [compute/azure-spring-apps](../compute/azure-spring-apps/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $6.07 | $184.62 | $2,215.44 |
| [compute/azure-spring-apps-v2](../compute/azure-spring-apps-v2/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $14.37 | $437.23 | $5,246.76 |
| [compute/azure-virtual-desktop](../compute/azure-virtual-desktop/examples/cost-estimate/README.md) | eastus | Partial | Example usage only | $0.40 | $12.15 | $145.74 |
| [compute/azure-vmss-autoscale](../compute/azure-vmss-autoscale/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.06 | $153.96 | $1,847.52 |
| [compute/batch-processing-azure-batch](../compute/batch-processing-azure-batch/examples/cost-estimate/README.md) | eastus | Partial | Example usage only | $0.39 | $11.79 | $141.46 |
| [compute/container-apps-dapr](../compute/container-apps-dapr/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.94 | $28.68 | $344.15 |
| [compute/container-apps-jobs](../compute/container-apps-jobs/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [compute/container-apps-microservices](../compute/container-apps-microservices/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $0.87 | $26.41 | $316.91 |
| [compute/container-instances](../compute/container-instances/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.25 | $68.56 | $822.70 |
| [compute/functions-durable](../compute/functions-durable/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [compute/functions-flex-consumption](../compute/functions-flex-consumption/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [compute/functions-premium-event-driven](../compute/functions-premium-event-driven/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.58 | $169.77 | $2,037.28 |
| [compute/quantum-classical-integration](../compute/quantum-classical-integration/examples/cost-estimate/README.md) | eastus | Partial | Example usage only | $0.39 | $11.76 | $141.10 |
| [compute/service-fabric-managed](../compute/service-fabric-managed/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $15.29 | $465.08 | $5,581.01 |
| [compute/service-fabric-stateful](../compute/service-fabric-stateful/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.06 | $168.77 |
| [data/azure-cache-redis](../data/azure-cache-redis/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $4.58 | $139.39 | $1,672.68 |
| [data/azure-data-explorer](../data/azure-data-explorer/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $4.03 | $122.57 | $1,470.84 |
| [data/azure-data-factory](../data/azure-data-factory/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.82 | $24.80 | $297.60 |
| [data/azure-databricks](../data/azure-databricks/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.75 | $22.93 | $275.10 |
| [data/azure-hdinsight](../data/azure-hdinsight/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $13.98 | $167.81 |
| [data/azure-purview](../data/azure-purview/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [data/azure-synapse-analytics](../data/azure-synapse-analytics/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $13.98 | $167.81 |
| [data/cosmos-db-multi-region](../data/cosmos-db-multi-region/examples/cost-estimate/README.md) | eastus, westus | Partial | Capacity + examples | $6.52 | $198.41 | $2,380.92 |
| [data/cosmos-db-serverless](../data/cosmos-db-serverless/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.47 | $14.30 | $171.60 |
| [data/cosmos-db-synapse-link](../data/cosmos-db-synapse-link/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.23 | $37.34 | $448.13 |
| [data/data-factory-etl](../data/data-factory-etl/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.80 | $54.63 | $655.59 |
| [data/data-lake-with-azure-data-lake-storage](../data/data-lake-with-azure-data-lake-storage/examples/cost-estimate/README.md) | eastus | Partial | Example usage only | $0.39 | $11.74 | $140.86 |
| [data/databricks-delta-lake](../data/databricks-delta-lake/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.76 | $23.14 | $277.67 |
| [data/databricks-modern-analytics](../data/databricks-modern-analytics/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.76 | $23.14 | $277.67 |
| [data/databricks-unity-catalog](../data/databricks-unity-catalog/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.76 | $23.11 | $277.31 |
| [data/etl-data-factory-synapse](../data/etl-data-factory-synapse/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.82 | $24.98 | $299.81 |
| [data/event-hubs-capture](../data/event-hubs-capture/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $6.70 | $203.78 | $2,445.41 |
| [data/event-hubs-kafka](../data/event-hubs-kafka/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $3.58 | $108.93 | $1,307.21 |
| [data/fabric-real-time-analytics](../data/fabric-real-time-analytics/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.90 | $57.78 | $693.41 |
| [data/microsoft-fabric-analytics](../data/microsoft-fabric-analytics/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $13.98 | $167.81 |
| [data/purview-data-governance](../data/purview-data-governance/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.18 | $35.93 | $431.21 |
| [data/real-time-analytics-stream-analytics](../data/real-time-analytics-stream-analytics/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $10.79 | $328.15 | $3,937.78 |
| [data/stream-analytics](../data/stream-analytics/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $8.37 | $254.70 | $3,056.40 |
| [data/stream-analytics-powerbi](../data/stream-analytics-powerbi/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $9.10 | $276.83 | $3,322.01 |
| [data/synapse-analytics-end-to-end](../data/synapse-analytics-end-to-end/examples/cost-estimate/README.md) | eastus | Partial | Example usage only | $0.39 | $11.74 | $140.86 |
| [data/synapse-link-cosmos](../data/synapse-link-cosmos/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $13.98 | $167.81 |
| [database/azure-cosmosdb-cassandra](../database/azure-cosmosdb-cassandra/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $1.99 | $60.52 | $726.24 |
| [database/azure-postgresql-geo-redundant](../database/azure-postgresql-geo-redundant/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $4.68 | $142.31 | $1,707.72 |
| [database/azure-sql-managed-instance-auto](../database/azure-sql-managed-instance-auto/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $15.07 | $458.28 | $5,499.32 |
| [database/cache-aside-redis-postgresql](../database/cache-aside-redis-postgresql/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $15.16 | $461.01 | $5,532.12 |
| [database/cosmos-db-postgresql](../database/cosmos-db-postgresql/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [database/cosmos-mongodb](../database/cosmos-mongodb/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [database/event-driven-redis-cosmos](../database/event-driven-redis-cosmos/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $7.15 | $217.36 | $2,608.37 |
| [database/managed-redis](../database/managed-redis/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $13.99 | $425.54 | $5,106.48 |
| [database/mariadb](../database/mariadb/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [database/mysql-flexible-ha](../database/mysql-flexible-ha/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $8.66 | $263.46 | $3,161.52 |
| [database/mysql-flexible-server](../database/mysql-flexible-server/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.86 | $26.21 | $314.52 |
| [database/postgresql-flexible-server](../database/postgresql-flexible-server/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.00 | $30.46 | $365.52 |
| [database/sql-database-security-module](../database/sql-database-security-module/examples/cost-estimate/README.md) | eastus | Partial | Capacity only | $0.48 | $14.72 | $176.62 |
| [database/sql-elastic-pools](../database/sql-elastic-pools/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $7.70 | $234.32 | $2,811.85 |
| [database/sql-hyperscale](../database/sql-hyperscale/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $9.30 | $282.98 | $3,395.80 |
| [database/sql-ledger](../database/sql-ledger/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $7.93 | $241.29 | $2,895.47 |
| [database/sql-managed-instance](../database/sql-managed-instance/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $24.66 | $750.21 | $9,002.49 |
| [database/write-through-redis-sql](../database/write-through-redis-sql/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $7.12 | $216.58 | $2,598.99 |
| [devops/acr-premium](../devops/acr-premium/examples/cost-estimate/README.md) | eastus2, northeurope, westus2 | Partial | Capacity + examples | $5.45 | $165.88 | $1,990.53 |
| [devops/acr-tasks](../devops/acr-tasks/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.12 | $34.08 | $408.91 |
| [devops/app-configuration-feature-flags](../devops/app-configuration-feature-flags/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.65 | $50.33 | $603.96 |
| [devops/azure-dashboard](../devops/azure-dashboard/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/azure-dev-box](../devops/azure-dev-box/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/azure-load-testing](../devops/azure-load-testing/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.95 | $29.03 | $348.41 |
| [devops/azure-load-testing-new](../devops/azure-load-testing-new/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.95 | $28.80 | $345.60 |
| [devops/azure-managed-grafana](../devops/azure-managed-grafana/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $3.14 | $95.40 | $1,144.79 |
| [devops/azure-monitor-baseline](../devops/azure-monitor-baseline/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.50 | $15.30 | $183.60 |
| [devops/azure-monitor-logs](../devops/azure-monitor-logs/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/backup-disaster-recovery](../devops/backup-disaster-recovery/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/backup-recovery-vault](../devops/backup-recovery-vault/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/chaos-studio](../devops/chaos-studio/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/cicd-pipeline-azure-devops](../devops/cicd-pipeline-azure-devops/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $0.96 | $29.10 | $349.14 |
| [devops/container-registry-geo-replication](../devops/container-registry-geo-replication/examples/cost-estimate/README.md) | eastus, westeurope, westus2 | Partial | Capacity + examples | $5.38 | $163.61 | $1,963.29 |
| [devops/deployment-environments](../devops/deployment-environments/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/devtest-labs](../devops/devtest-labs/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/grafana-prometheus](../devops/grafana-prometheus/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $3.14 | $95.40 | $1,144.79 |
| [devops/image-builder](../devops/image-builder/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/lab-services](../devops/lab-services/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/managed-grafana](../devops/managed-grafana/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $3.08 | $93.80 | $1,125.59 |
| [devops/monitor-alerts-action-groups](../devops/monitor-alerts-action-groups/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.50 | $15.30 | $183.60 |
| [devops/monitor-workbooks](../devops/monitor-workbooks/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/service-health-alerts](../devops/service-health-alerts/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [devops/site-recovery](../devops/site-recovery/examples/cost-estimate/README.md) | westus2 | Partial | Log ingestion only | $0.38 | $11.50 | $138.00 |
| [disaster-recovery/aks-cross-region](../disaster-recovery/aks-cross-region/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $32.87 | $999.94 | $11,999.34 |
| [disaster-recovery/backup-policy-vms](../disaster-recovery/backup-policy-vms/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [disaster-recovery/backup-vault](../disaster-recovery/backup-vault/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [disaster-recovery/backup-vms](../disaster-recovery/backup-vms/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [disaster-recovery/site-recovery](../disaster-recovery/site-recovery/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [disaster-recovery/site-recovery-avs](../disaster-recovery/site-recovery-avs/examples/cost-estimate/README.md) | westus2 | Partial | Log ingestion only | $0.38 | $11.50 | $138.00 |
| [disaster-recovery/sql-auto-failover](../disaster-recovery/sql-auto-failover/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $24.98 | $759.74 | $9,116.91 |
| [governance/azure-advisor](../governance/azure-advisor/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/azure-blueprints](../governance/azure-blueprints/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/azure-lighthouse](../governance/azure-lighthouse/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/azure-policy-initiatives](../governance/azure-policy-initiatives/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/azure-sandbox](../governance/azure-sandbox/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/azure-tags-governance](../governance/azure-tags-governance/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/cost-management](../governance/cost-management/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/enterprise-scale-landing-zone](../governance/enterprise-scale-landing-zone/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $30.57 | $929.95 | $11,159.40 |
| [governance/management-groups](../governance/management-groups/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/policy-exemptions](../governance/policy-exemptions/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/resource-graph](../governance/resource-graph/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [governance/sovereign-landing-zone](../governance/sovereign-landing-zone/examples/cost-estimate/README.md) | eastus2 | Partial | Logs or secrets only | $0.45 | $13.83 | $165.96 |
| [governance/waf-governance](../governance/waf-governance/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [hpc/cyclecloud-hpc](../hpc/cyclecloud-hpc/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.07 | $154.19 | $1,850.33 |
| [hpc/cyclecloud-slurm](../hpc/cyclecloud-slurm/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.59 | $169.96 | $2,039.52 |
| [hybrid/arc-data-services](../hybrid/arc-data-services/examples/cost-estimate/README.md) | eastus2\* | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [hybrid/arc-enabled-kubernetes](../hybrid/arc-enabled-kubernetes/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [hybrid/arc-enabled-sql](../hybrid/arc-enabled-sql/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.06 | $168.77 |
| [hybrid/arc-kubernetes](../hybrid/arc-kubernetes/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [hybrid/arc-sql-server](../hybrid/arc-sql-server/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [hybrid/azure-migrate](../hybrid/azure-migrate/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [hybrid/azure-stack-hci](../hybrid/azure-stack-hci/examples/cost-estimate/README.md) | eastus2 | Partial | Logs or secrets only | $0.45 | $13.83 | $165.96 |
| [hybrid/azure-vmware-solution](../hybrid/azure-vmware-solution/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $529.55 | $16,107.26 | $193,287.07 |
| [industry/azure-arc](../industry/azure-arc/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.49 | $14.83 | $177.96 |
| [industry/azure-digital-twins](../industry/azure-digital-twins/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.00 | $60.70 | $728.40 |
| [industry/azure-maps](../industry/azure-maps/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [industry/azure-operator-nexus](../industry/azure-operator-nexus/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [industry/azure-orbital](../industry/azure-orbital/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [industry/connected-factory-iiot](../industry/connected-factory-iiot/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.00 | $60.93 | $731.21 |
| [industry/finance-payment-fraud](../industry/finance-payment-fraud/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $17.74 | $539.66 | $6,475.97 |
| [industry/gaming-backend](../industry/gaming-backend/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $41.22 | $1,253.68 | $15,044.21 |
| [industry/healthcare-apis-fhir](../industry/healthcare-apis-fhir/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.06 | $168.77 |
| [industry/iot-central](../industry/iot-central/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [industry/iot-hub-architecture](../industry/iot-hub-architecture/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $6.14 | $186.71 | $2,240.50 |
| [industry/iot-hub-dps](../industry/iot-hub-dps/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.31 | $39.80 | $477.60 |
| [industry/retail-personalization](../industry/retail-personalization/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $9.47 | $287.94 | $3,455.28 |
| [industry/sap-on-azure](../industry/sap-on-azure/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $93.93 | $2,857.05 | $34,284.60 |
| [industry/swift-on-azure](../industry/swift-on-azure/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $22.71 | $690.91 | $8,290.86 |
| [integration/api-gateway-application-gateway](../integration/api-gateway-application-gateway/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $17.65 | $536.79 | $6,441.53 |
| [integration/apim-consumption](../integration/apim-consumption/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.57 | $17.30 | $207.60 |
| [integration/apim-developer-portal](../integration/apim-developer-portal/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $1.97 | $59.82 | $717.86 |
| [integration/apim-event-grid-fanout](../integration/apim-event-grid-fanout/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.05 | $62.37 | $748.49 |
| [integration/azure-communication-services](../integration/azure-communication-services/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [integration/azure-event-grid](../integration/azure-event-grid/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.48 | $14.54 | $174.48 |
| [integration/azure-logic-apps-consumption](../integration/azure-logic-apps-consumption/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [integration/azure-notification-hubs](../integration/azure-notification-hubs/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [integration/azure-service-bus-geo-dr](../integration/azure-service-bus-geo-dr/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $44.97 | $1,367.95 | $16,415.40 |
| [integration/communication-services](../integration/communication-services/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [integration/data-share](../integration/data-share/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.51 | $15.55 | $186.66 |
| [integration/event-driven-architecture](../integration/event-driven-architecture/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $0.73 | $22.14 | $265.68 |
| [integration/event-grid-driven](../integration/event-grid-driven/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.82 | $24.99 | $299.83 |
| [integration/event-grid-mqtt](../integration/event-grid-mqtt/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.17 | $35.70 | $428.40 |
| [integration/event-hubs-functions-performance](../integration/event-hubs-functions-performance/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $7.01 | $213.34 | $2,560.07 |
| [integration/event-hubs-schema-registry](../integration/event-hubs-schema-registry/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.17 | $35.70 | $428.40 |
| [integration/logic-apps-enterprise](../integration/logic-apps-enterprise/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $16.41 | $499.01 | $5,988.11 |
| [integration/logic-apps-standard](../integration/logic-apps-standard/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $6.22 | $189.20 | $2,270.37 |
| [integration/notification-hubs-mobile-push](../integration/notification-hubs-mobile-push/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $7.35 | $223.61 | $2,683.34 |
| [integration/serverless-api](../integration/serverless-api/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $1.97 | $59.82 | $717.86 |
| [integration/service-bus-dlq](../integration/service-bus-dlq/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.78 | $23.61 | $283.34 |
| [integration/service-bus-messaging](../integration/service-bus-messaging/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.78 | $23.64 | $283.70 |
| [integration/service-bus-premium](../integration/service-bus-premium/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $22.71 | $690.88 | $8,290.50 |
| [networking/agic-aks](../networking/agic-aks/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $21.45 | $652.55 | $7,830.60 |
| [networking/apim-internal-vnet](../networking/apim-internal-vnet/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.03 | $61.83 | $742.01 |
| [networking/application-gateway-v2](../networking/application-gateway-v2/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $16.13 | $490.49 | $5,885.88 |
| [networking/azure-bastion](../networking/azure-bastion/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.13 | $156.15 | $1,873.80 |
| [networking/azure-firewall-manager](../networking/azure-firewall-manager/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $8.67 | $263.80 | $3,165.55 |
| [networking/azure-private-dns-resolver](../networking/azure-private-dns-resolver/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $6.37 | $193.80 | $2,325.60 |
| [networking/azure-route-server](../networking/azure-route-server/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.57 | $17.45 | $209.40 |
| [networking/azure-virtual-network-manager](../networking/azure-virtual-network-manager/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [networking/ddos-protection](../networking/ddos-protection/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $97.35 | $2,961.00 | $35,531.98 |
| [networking/dns-private-resolver](../networking/dns-private-resolver/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $12.37 | $376.30 | $4,515.60 |
| [networking/expressroute-vpn-coexist](../networking/expressroute-vpn-coexist/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $13.53 | $411.65 | $4,939.80 |
| [networking/expressroute-vpn-failover](../networking/expressroute-vpn-failover/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $14.52 | $441.58 | $5,298.96 |
| [networking/firewall-premium](../networking/firewall-premium/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $42.69 | $1,298.60 | $15,583.20 |
| [networking/front-door-private-link](../networking/front-door-private-link/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $11.34 | $344.80 | $4,137.54 |
| [networking/front-door-waf](../networking/front-door-waf/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $15.06 | $457.95 | $5,495.34 |
| [networking/hub-spoke-topology](../networking/hub-spoke-topology/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $30.50 | $927.73 | $11,132.76 |
| [networking/ipv6-dual-stack](../networking/ipv6-dual-stack/examples/cost-estimate/README.md) | eastus | Partial | Example usage only | $0.38 | $11.54 | $138.48 |
| [networking/load-balancer-internal](../networking/load-balancer-internal/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.05 | $32.05 | $384.60 |
| [networking/nat-gateway-secure-egress](../networking/nat-gateway-secure-egress/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.78 | $54.18 | $650.21 |
| [networking/network-security-module](../networking/network-security-module/examples/cost-estimate/README.md) | eastus | Blocked | No priced rows | — | — | — |
| [networking/network-watcher](../networking/network-watcher/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [networking/private-dns-zones](../networking/private-dns-zones/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.54 | $16.54 | $198.48 |
| [networking/private-endpoint-hub](../networking/private-endpoint-hub/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $12.92 | $392.91 | $4,714.90 |
| [networking/private-link-service](../networking/private-link-service/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [networking/secure-hybrid-network](../networking/secure-hybrid-network/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $40.34 | $1,226.95 | $14,723.40 |
| [networking/traffic-manager](../networking/traffic-manager/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $1.27 | $38.62 | $463.44 |
| [networking/virtual-wan](../networking/virtual-wan/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $6.45 | $196.30 | $2,355.60 |
| [networking/virtual-wan-hub-spoke](../networking/virtual-wan-hub-spoke/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $6.45 | $196.30 | $2,355.60 |
| [networking/vpn-gateway](../networking/vpn-gateway/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.61 | $170.75 | $2,049.00 |
| [reliability/availability-zones](../reliability/availability-zones/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $20.78 | $632.11 | $7,585.32 |
| [reliability/deployment-stamps](../reliability/deployment-stamps/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $7.89 | $240.10 | $2,881.20 |
| [reliability/health-endpoint-monitoring](../reliability/health-endpoint-monitoring/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $3.17 | $96.29 | $1,155.48 |
| [reliability/mission-critical-baseline](../reliability/mission-critical-baseline/examples/cost-estimate/README.md) | eastus, westus2 | Partial | Capacity + examples | $55.61 | $1,691.57 | $20,298.78 |
| [reliability/mission-critical-web](../reliability/mission-critical-web/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $40.42 | $1,229.56 | $14,754.66 |
| [reliability/multi-region-active-active](../reliability/multi-region-active-active/examples/cost-estimate/README.md) | eastus, westus2 | Partial | Capacity + examples | $9.00 | $273.74 | $3,284.82 |
| [security/azure-attestation](../security/azure-attestation/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [security/azure-confidential-computing](../security/azure-confidential-computing/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.06 | $153.96 | $1,847.52 |
| [security/azure-ddos-ip-protection](../security/azure-ddos-ip-protection/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $97.23 | $2,957.35 | $35,488.18 |
| [security/azure-key-vault-advanced](../security/azure-key-vault-advanced/examples/cost-estimate/README.md) | eastus2 | Partial | Logs or secrets only | $0.45 | $13.83 | $165.96 |
| [security/azure-payment-hsm](../security/azure-payment-hsm/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [security/azure-sentinel](../security/azure-sentinel/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $1.56 | $47.60 | $571.20 |
| [security/azure-sentinel-siem](../security/azure-sentinel-siem/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $1.60 | $48.60 | $583.20 |
| [security/confidential-computing](../security/confidential-computing/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $9.67 | $294.15 | $3,529.80 |
| [security/defender-for-cloud](../security/defender-for-cloud/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [security/defender-for-containers](../security/defender-for-containers/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.78 | $175.86 | $2,110.32 |
| [security/defender-for-iot](../security/defender-for-iot/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.28 | $38.80 | $465.60 |
| [security/entra-external-id](../security/entra-external-id/examples/cost-estimate/README.md) | eastus | Partial | Log ingestion only | $0.38 | $11.50 | $138.00 |
| [security/entra-external-id-b2c](../security/entra-external-id-b2c/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.86 | $26.24 | $314.88 |
| [security/key-vault-managed-hsm](../security/key-vault-managed-hsm/examples/cost-estimate/README.md) | eastus2 | Partial | Logs or secrets only | $0.45 | $13.83 | $165.96 |
| [security/managed-identity-federation](../security/managed-identity-federation/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [security/microsoft-defender-for-cloud](../security/microsoft-defender-for-cloud/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [security/pim](../security/pim/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.47 | $14.30 | $171.58 |
| [security/pim-conditional-access](../security/pim-conditional-access/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [security/policy-governance-landing-zone](../security/policy-governance-landing-zone/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [security/zero-trust-access](../security/zero-trust-access/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $50.79 | $1,544.98 | $18,539.71 |
| [security/zero-trust-network-firewall](../security/zero-trust-network-firewall/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $47.31 | $1,438.94 | $17,267.26 |
| [storage/azure-backup-blobs](../storage/azure-backup-blobs/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [storage/azure-container-storage](../storage/azure-container-storage/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $51.43 | $1,564.32 | $18,771.84 |
| [storage/azure-elastic-san](../storage/azure-elastic-san/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $3.15 | $95.72 | $1,148.64 |
| [storage/azure-file-sync](../storage/azure-file-sync/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.64 | $19.42 | $232.98 |
| [storage/azure-netapp-files](../storage/azure-netapp-files/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $20.31 | $617.80 | $7,413.55 |
| [storage/azure-storage-account-secure](../storage/azure-storage-account-secure/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.47 | $14.27 | $171.22 |
| [storage/managed-disks-zrs](../storage/managed-disks-zrs/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $4.62 | $140.52 | $1,686.24 |
| [storage/netapp-cross-region](../storage/netapp-cross-region/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $79.69 | $2,423.80 | $29,085.65 |
| [storage/storage-lifecycle-mgmt](../storage/storage-lifecycle-mgmt/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.47 | $14.27 | $171.22 |
| [web/api-center](../web/api-center/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.03 | $61.83 | $742.01 |
| [web/api-management-developer-portal](../web/api-management-developer-portal/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $2.03 | $61.83 | $742.01 |
| [web/app-gateway-waf-v2](../web/app-gateway-waf-v2/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $16.13 | $490.49 | $5,885.88 |
| [web/app-service-autoscale](../web/app-service-autoscale/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $7.89 | $240.10 | $2,881.20 |
| [web/app-service-landing-zone](../web/app-service-landing-zone/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $4.17 | $126.98 | $1,523.76 |
| [web/azure-app-service-environment](../web/azure-app-service-environment/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $9.72 | $295.58 | $3,546.96 |
| [web/azure-front-door-cdn](../web/azure-front-door-cdn/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $1.64 | $49.74 | $596.82 |
| [web/azure-static-web-apps-api](../web/azure-static-web-apps-api/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.75 | $22.80 | $273.60 |
| [web/azure-web-pubsub](../web/azure-web-pubsub/examples/cost-estimate/README.md) | eastus2 | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [web/basic-web-application](../web/basic-web-application/examples/cost-estimate/README.md) | eastus | Partial | Capacity + examples | $1.27 | $38.66 | $463.90 |
| [web/cdn-blob-static-site](../web/cdn-blob-static-site/examples/cost-estimate/README.md) | eastus2 | Partial | Example usage only | $0.46 | $14.03 | $168.41 |
| [web/moodle-netapp-files](../web/moodle-netapp-files/examples/cost-estimate/README.md) | eastus\* | Partial | Capacity only | $28.69 | $872.67 | $10,471.99 |
| [web/multi-region-web-app](../web/multi-region-web-app/examples/cost-estimate/README.md) | Global, eastus, westus2 | Partial | Capacity + examples | $5.64 | $171.47 | $2,057.61 |
| [web/signalr-realtime](../web/signalr-realtime/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $3.47 | $105.60 | $1,267.17 |
| [web/static-web-apps-cdn](../web/static-web-apps-cdn/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.76 | $23.27 | $279.22 |
| [web/static-web-apps-hybrid](../web/static-web-apps-hybrid/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $0.75 | $22.80 | $273.60 |
| [web/static-website](../web/static-website/examples/cost-estimate/README.md) | eastus | Partial | Log ingestion only | $0.38 | $11.50 | $138.00 |
| [web/wordpress-aks](../web/wordpress-aks/examples/cost-estimate/README.md) | eastus\* | Partial | Capacity + examples | $4.48 | $136.37 | $1,636.44 |
| [web/wordpress-app-service](../web/wordpress-app-service/examples/cost-estimate/README.md) | eastus\* | Partial | Capacity + examples | $8.46 | $257.38 | $3,088.56 |

## Companion estimates

| Use case | Regions | Status | Priced scope | Day | Month | Year |
|---|---|---|---|---:|---:|---:|
| [ai-ml/azure-ai-foundry-agent-baseline/agent-pool](../ai-ml/azure-ai-foundry-agent-baseline/agent-pool/examples/cost-estimate/README.md) | eastus2\* | Blocked | No priced rows | — | — | — |
| [ai-ml/azure-ai-foundry-agent-baseline/stock-requests](../ai-ml/azure-ai-foundry-agent-baseline/stock-requests/examples/cost-estimate/README.md) | eastus2\* | Blocked | No priced rows | — | — | — |
| [ai-ml/basic-foundry-chat/landing-zone](../ai-ml/basic-foundry-chat/landing-zone/examples/cost-estimate/README.md) | eastus\* | Partial | Capacity + examples | $0.48 | $14.64 | $175.68 |
| [compute/aks-baseline/examples/gitops](../compute/aks-baseline/examples/gitops/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [compute/aks-baseline/firewall-egress](../compute/aks-baseline/firewall-egress/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $39.79 | $1,210.31 | $14,523.72 |
| [compute/aks-secure-baseline-pci/supply-chain](../compute/aks-secure-baseline-pci/supply-chain/examples/cost-estimate/README.md) | eastus\* | Partial | Capacity + examples | $3.81 | $116.02 | $1,392.30 |
| [compute/azure-container-apps-jobs/atlas-private-link](../compute/azure-container-apps-jobs/atlas-private-link/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity + examples | $0.24 | $7.32 | $87.84 |
| [compute/azure-container-apps-jobs/raincode-compiler](../compute/azure-container-apps-jobs/raincode-compiler/examples/cost-estimate/README.md) | eastus\* | Partial | Example usage only | $0.06 | $1.80 | $21.60 |
| [compute/azure-virtual-desktop/azure-local](../compute/azure-virtual-desktop/azure-local/examples/cost-estimate/README.md) | eastus2\* | Blocked | No priced rows | — | — | — |
| [compute/azure-virtual-desktop/bcdr](../compute/azure-virtual-desktop/bcdr/examples/cost-estimate/README.md) | centralus, eastus2\* | Partial | Capacity + examples | $1.60 | $48.74 | $584.88 |
| [compute/azure-virtual-desktop/windows-365](../compute/azure-virtual-desktop/windows-365/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity only | $1.20 | $36.50 | $438.00 |
| [data/event-hubs-kafka/mainframe-cdc](../data/event-hubs-kafka/mainframe-cdc/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [database/sql-database-security-module/zos-oltp](../database/sql-database-security-module/zos-oltp/examples/cost-estimate/README.md) | eastus\* | Blocked | No priced rows | — | — | — |
| [database/sql-managed-instance/hsm-tde](../database/sql-managed-instance/hsm-tde/examples/cost-estimate/README.md) | eastus2, westus2\* | Partial | Capacity + examples | $0.48 | $14.64 | $175.68 |
| [database/sql-managed-instance/ims-rehost](../database/sql-managed-instance/ims-rehost/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [devops/cicd-pipeline-azure-devops/examples/aks-release](../devops/cicd-pipeline-azure-devops/examples/aks-release/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [devops/cicd-pipeline-azure-devops/examples/reviewed-infrastructure](../devops/cicd-pipeline-azure-devops/examples/reviewed-infrastructure/examples/cost-estimate/README.md) | eastus\* | Partial | Example usage only | $0.01 | $0.26 | $3.10 |
| [governance/enterprise-scale-landing-zone/examples/subscription-vending](../governance/enterprise-scale-landing-zone/examples/subscription-vending/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [governance/enterprise-scale-landing-zone/examples/tenant-migration](../governance/enterprise-scale-landing-zone/examples/tenant-migration/examples/cost-estimate/README.md) | eastus\* | Partial | Capacity + examples | $0.42 | $12.67 | $152.02 |
| [hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/connected](../hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/connected/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/edge](../hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/edge/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [hybrid/azure-migrate/skytap-power](../hybrid/azure-migrate/skytap-power/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [hybrid/azure-stack-hci/aks-baseline](../hybrid/azure-stack-hci/aks-baseline/examples/cost-estimate/README.md) | eastus\* | Partial | Log ingestion only | $0.38 | $11.50 | $138.00 |
| [industry/sap-on-azure/internet-connectivity](../industry/sap-on-azure/internet-connectivity/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity only | $15.67 | $476.69 | $5,720.28 |
| [industry/sap-on-azure/internet-connectivity/workload-side](../industry/sap-on-azure/internet-connectivity/workload-side/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity + examples | $18.43 | $560.66 | $6,727.92 |
| [industry/sap-on-azure/landscape](../industry/sap-on-azure/landscape/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity only | $39.62 | $1,205.00 | $14,460.03 |
| [industry/sap-on-azure/netweaver-windows](../industry/sap-on-azure/netweaver-windows/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity only | $6.75 | $205.46 | $2,465.52 |
| [industry/sap-on-azure/oracle-production](../industry/sap-on-azure/oracle-production/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity only | $210.24 | $6,394.88 | $76,738.56 |
| [industry/sap-on-azure/suse-automation](../industry/sap-on-azure/suse-automation/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [integration/logic-apps-standard/ibm-mq](../integration/logic-apps-standard/ibm-mq/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [networking/agic-aks/multitenant-gateway](../networking/agic-aks/multitenant-gateway/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $17.09 | $519.69 | $6,236.28 |
| [networking/apim-internal-vnet/protected-api](../networking/apim-internal-vnet/protected-api/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity + examples | $21.70 | $660.07 | $7,920.89 |
| [networking/azure-route-server/routed-appliances](../networking/azure-route-server/routed-appliances/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity only | $4.85 | $147.46 | $1,769.52 |
| [networking/expressroute-vpn-coexist/private-peering](../networking/expressroute-vpn-coexist/private-peering/examples/cost-estimate/README.md) | Zone 1 only\* | Partial | Capacity only | $4.77 | $145.00 | $1,740.00 |
| [networking/front-door-private-link/aks-gateway/cluster](../networking/front-door-private-link/aks-gateway/cluster/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $20.09 | $610.94 | $7,331.28 |
| [networking/front-door-private-link/aks-gateway/edge](../networking/front-door-private-link/aks-gateway/edge/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity + examples | $11.34 | $344.80 | $4,137.54 |
| [networking/front-door-private-link/mission-critical-http/global](../networking/front-door-private-link/mission-critical-http/global/examples/cost-estimate/README.md) | Global, eastus2\* | Partial | Capacity + examples | $11.44 | $347.88 | $4,174.50 |
| [networking/front-door-private-link/mission-critical-http/regional](../networking/front-door-private-link/mission-critical-http/regional/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity + examples | $20.10 | $611.50 | $7,338.00 |
| [networking/front-door-waf/multi-cdn-content](../networking/front-door-waf/multi-cdn-content/examples/cost-estimate/README.md) | Global, eastus2, westus2 | Partial | Capacity + examples | $18.79 | $571.46 | $6,857.46 |
| [networking/front-door-waf/regional-private-origins](../networking/front-door-waf/regional-private-origins/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $18.78 | $571.10 | $6,853.14 |
| [networking/private-endpoint-hub/cross-tenant-app](../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $6.63 | $201.68 | $2,420.14 |
| [networking/virtual-wan/department-routing](../networking/virtual-wan/department-routing/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $13.47 | $409.62 | $4,915.44 |
| [networking/virtual-wan/massive-scale](../networking/virtual-wan/massive-scale/examples/cost-estimate/README.md) | eastus2, westus2\* | Partial | Capacity + examples | $158.76 | $4,828.88 | $57,946.56 |
| [networking/virtual-wan/massive-scale/workload-spokes](../networking/virtual-wan/massive-scale/workload-spokes/examples/cost-estimate/README.md) | eastus2\* | Partial | Log ingestion only | $0.45 | $13.80 | $165.60 |
| [networking/virtual-wan/private-link-dns](../networking/virtual-wan/private-link-dns/examples/cost-estimate/README.md) | eastus2, westus2 | Partial | Capacity + examples | $96.33 | $2,930.14 | $35,161.68 |
| [networking/vpn-gateway/domain-replicas](../networking/vpn-gateway/domain-replicas/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity only | $9.63 | $293.04 | $3,516.48 |
| [reliability/availability-zones/sharepoint](../reliability/availability-zones/sharepoint/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity only | $72.19 | $2,195.84 | $26,350.08 |
| [reliability/availability-zones/vm-workload](../reliability/availability-zones/vm-workload/examples/cost-estimate/README.md) | eastus2\* | Partial | Capacity + examples | $31.25 | $950.62 | $11,407.44 |
| [security/azure-sentinel-siem/incident-response](../security/azure-sentinel-siem/incident-response/examples/cost-estimate/README.md) | eastus2\* | Blocked | No priced rows | — | — | — |
| [security/defender-for-cloud/workload-benchmark](../security/defender-for-cloud/workload-benchmark/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [security/microsoft-defender-for-cloud/xdr](../security/microsoft-defender-for-cloud/xdr/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [security/pim-conditional-access/exchange-pilot](../security/pim-conditional-access/exchange-pilot/examples/cost-estimate/README.md) | Unresolved | Blocked | No priced rows | — | — | — |
| [security/zero-trust-network-firewall/tic-export](../security/zero-trust-network-firewall/tic-export/examples/cost-estimate/README.md) | eastus2\* | Blocked | No priced rows | — | — | — |
| [storage/azure-netapp-files/teamcenter/baseline](../storage/azure-netapp-files/teamcenter/baseline/examples/cost-estimate/README.md) | eastus2\* | Blocked | No priced rows | — | — | — |
| [storage/netapp-cross-region/enterprise-share](../storage/netapp-cross-region/enterprise-share/examples/cost-estimate/README.md) | eastus, westus2 | Blocked | No priced rows | — | — | — |
| [web/azure-app-service-environment/enterprise-workload](../web/azure-app-service-environment/enterprise-workload/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $65.82 | $2,001.96 | $24,023.52 |
| [web/basic-web-application/private-onprem](../web/basic-web-application/private-onprem/examples/cost-estimate/README.md) | eastus2 | Partial | Capacity + examples | $5.38 | $163.63 | $1,963.57 |
