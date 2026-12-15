# Cost estimate for `ai-ml/azure-openai-chat-baseline`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $11.78 | $358.43 | $4,301.16 |
| Including example usage | $12.37 | $376.36 | $4,516.33 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** Continuous backup is configured with interval and retention settings for periodic backups. Resolve the backup policy and tier before sizing it. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_service_plan.main`](../../terraform/app-service.tf) | eastus | Capacity · P1 v3 App (1 Hour) · 730 × $0.155 | $3.72 | $113.15 | $1,357.80 |
| [`azurerm_cosmosdb_account.main`](../../terraform/cosmos-db.tf) | eastus | Example · 1M RUs (1M) · 1 × $0.25 | $0.01 | $0.25 | $3.00 |
| [`azurerm_cosmosdb_account.main`](../../terraform/cosmos-db.tf) | eastus | Example · Data Stored (1 GB/Month) · 1 × $0.25 | $0.01 | $0.25 | $3.00 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_cognitive_deployment.gpt4`](../../terraform/openai.tf) | eastus | Example · gpt 4o 1120 Inp regnl Tokens (1K) · 1,000 × $0.00275 | $0.09 | $2.75 | $33.00 |
| [`azurerm_cognitive_deployment.gpt4`](../../terraform/openai.tf) | eastus | Example · gpt 4o 1120 Outp regnl Tokens (1K) · 250 × $0.011 | $0.09 | $2.75 | $33.00 |
| [`azurerm_cognitive_deployment.embedding`](../../terraform/openai.tf) | eastus | Example · text-embedding-3-large-regional Tokens (1K) · 1,000 × $0.000143 | $0.004701 | $0.14 | $1.72 |
| [`azurerm_search_service.main`](../../terraform/search.tf) | eastus | Capacity · Standard S1 Unit (1 Hour) · 730 × $0.336 | $8.06 | $245.28 | $2,943.36 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0208 | $0.01 | $0.21 | $2.50 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |

## Quantity assumptions

- `azurerm_service_plan.main` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_cosmosdb_account.main` — Example of 200,000 operations at 5 RU and 1 GB stored per account per month.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_cognitive_deployment.gpt4` — Example for gpt-4o 2024-11-20 at 1,000,000 uncached input tokens per deployment monthly.
- `azurerm_cognitive_deployment.gpt4` — Example for gpt-4o 2024-11-20 at 250,000 output tokens per deployment monthly.
- `azurerm_cognitive_deployment.embedding` — Example for text-embedding-3-large 1 at 1,000,000 uncached input tokens per deployment monthly.
- `azurerm_search_service.main` — S1, 730 hours. Services × replicas × partitions = 1 × 1 × 1.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `DB_CosmosDB` — `ServerlessRUsMillions`, `StorageGB`
- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Starter_Embedding` — `Quantity`
- `Starter_GPT4oInput` — `Quantity`
- `Starter_GPT4oOutput` — `Quantity`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $11.84 | $360.04 | $4,320.45 |
| M (1×) | $12.37 | $376.36 | $4,516.33 |
| L (4×) | $15.28 | $464.65 | $5,575.85 |
| XL (10×) | $21.08 | $641.24 | $7,694.88 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.main`](../../terraform/app-service.tf)
- Use measured RU and storage. Check analytical storage and backup. [`azurerm_cosmosdb_account.main`](../../terraform/cosmos-db.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check monitored time series, evaluation frequency and notifications. [`azurerm_monitor_metric_alert.openai_tokens`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.openai_errors`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.app_service_response_time`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.cosmos_ru`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.search_throttling`](../../terraform/monitoring.tf)
- GPT-4o 2024-11-20 is legacy. Active offers retire April 14, 2027. Annual figures extrapolate the current rate and exclude migration costs. Verify regional Standard access, actual token counts and cached usage. [`azurerm_cognitive_deployment.gpt4`](../../terraform/openai.tf)
- Text-embedding-3-large v1 has a scheduled retirement of February 9, 2028. Verify regional Standard access, actual token counts and cached usage. [`azurerm_cognitive_deployment.embedding`](../../terraform/openai.tf)
- Check semantic ranking, enrichment, image extraction and embedding usage separately. [`azurerm_search_service.main`](../../terraform/search.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/storage.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
