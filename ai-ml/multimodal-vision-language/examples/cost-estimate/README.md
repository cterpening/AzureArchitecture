# Cost estimate for `ai-ml/multimodal-vision-language`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.58 | $48.03 | $576.41 |
| Including example usage | $2.07 | $63.10 | $757.18 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus, eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_key_vault.main`](../../terraform/multimodal-vision-language.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_storage_account.main`](../../terraform/multimodal-vision-language.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.main`](../../terraform/multimodal-vision-language.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_cognitive_account.vision`](../../terraform/multimodal-vision-language.tf) | eastus2 | Example · Image Analysis Group 1 Transactions (1K) · 1 × $1.0 | $0.03 | $1.00 | $12.00 |
| [`azurerm_api_management.main`](../../terraform/multimodal-vision-language.tf) | eastus2 | Capacity · Developer Unit (1 Hour) · 730 × $0.0658 | $1.58 | $48.03 | $576.41 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_cognitive_account.vision` — Example of 1,000 Group 1 image analysis transactions per account per month.
- `azurerm_api_management.main` — Primary API Management capacity at 730 hours per unit.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/multimodal-vision-language.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/multimodal-vision-language.tf)
- Resolve exact rates for gpt-5.1 version 2025-11-13 and its deployment scope. Measure billed tokens separately from quota. [`azurerm_cognitive_deployment.gpt4o`](../../terraform/multimodal-vision-language.tf)
- Confirm vision feature group and add OCR, video or other image operations. [`azurerm_cognitive_account.vision`](../../terraform/multimodal-vision-language.tf)
- Confirm S0 speech rates and measure audio hours and synthesis characters. [`azurerm_cognitive_account.speech`](../../terraform/multimodal-vision-language.tf)
- Check regional replicas, workspace and self-hosted gateways, and data transfer. [`azurerm_api_management.main`](../../terraform/multimodal-vision-language.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Review any additional regions in the source. Only the listed regional, global or zone meters were priced.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
