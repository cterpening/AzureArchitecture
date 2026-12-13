# Cost estimate for `ai-ml/azure-applied-ai-services`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.52 | $15.80 | $189.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_cognitive_account.language`](../../terraform/azure-applied-ai-services.tf) | eastus2 | Example · Standard Text Records (1K) · 1 × $1.0 | $0.03 | $1.00 | $12.00 |
| [`azurerm_cognitive_account.vision`](../../terraform/azure-applied-ai-services.tf) | eastus2 | Example · Image Analysis Group 1 Transactions (1K) · 1 × $1.0 | $0.03 | $1.00 | $12.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_cognitive_account.language` — Example of 1,000 standard text records per account per month.
- `azurerm_cognitive_account.vision` — Example of 1,000 Group 1 image analysis transactions per account per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Check text length, operations and any custom model training. [`azurerm_cognitive_account.language`](../../terraform/azure-applied-ai-services.tf)
- Confirm vision feature group and add OCR, video or other image operations. [`azurerm_cognitive_account.vision`](../../terraform/azure-applied-ai-services.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
