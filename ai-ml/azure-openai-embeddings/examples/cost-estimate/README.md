# Cost estimate for `ai-ml/azure-openai-embeddings`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.47 | $14.18 | $170.12 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_cognitive_deployment.embeddings`](../../terraform/azure-openai-embeddings.tf) | eastus2 | Example · text-embedding-3-large-regional Tokens (1K) · 1,000 × $0.000143 | $0.004701 | $0.14 | $1.72 |
| [`azurerm_storage_account.main`](../../terraform/azure-openai-embeddings.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.main`](../../terraform/azure-openai-embeddings.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_cognitive_deployment.embeddings` — Example for text-embedding-3-large 1 at 1,000,000 uncached input tokens per deployment monthly.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Starter_Embedding` — `Quantity`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.003099 | $0.09 | $1.13 |
| M (1×) | $0.47 | $14.18 | $170.12 |
| L (4×) | $3.23 | $98.11 | $1,177.30 |
| XL (10×) | $8.74 | $265.97 | $3,191.64 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check model retirement, regional Standard eligibility, actual token counts, caching and any replacement model pricing. Retail rates alone do not establish availability. [`azurerm_cognitive_deployment.embeddings`](../../terraform/azure-openai-embeddings.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/azure-openai-embeddings.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
