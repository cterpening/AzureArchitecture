# Cost estimate for `industry/retail-personalization`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.83 | $268.64 | $3,223.68 |
| Including example usage | $9.47 | $287.94 | $3,455.28 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_cognitive_deployment.gpt4o`](../../terraform/retail-personalization.tf) | eastus2 | Example · gpt 4o 1120 Inp regnl Tokens (1K) · 1,000 × $0.00275 | $0.09 | $2.75 | $33.00 |
| [`azurerm_cognitive_deployment.gpt4o`](../../terraform/retail-personalization.tf) | eastus2 | Example · gpt 4o 1120 Outp regnl Tokens (1K) · 250 × $0.011 | $0.09 | $2.75 | $33.00 |
| [`azurerm_search_service.main`](../../terraform/retail-personalization.tf) | eastus2 | Capacity · Standard S1 Unit (1 Hour) · 730 × $0.336 | $8.06 | $245.28 | $2,943.36 |
| [`azurerm_cosmosdb_account.main`](../../terraform/retail-personalization.tf) | eastus2 | Capacity · 100 RU/s (1/Hour) · 2,920 × $0.008 | $0.77 | $23.36 | $280.32 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_cognitive_deployment.gpt4o` — Example for gpt-4o 2024-11-20 at 1,000,000 uncached input tokens per deployment monthly.
- `azurerm_cognitive_deployment.gpt4o` — Example for gpt-4o 2024-11-20 at 250,000 output tokens per deployment monthly.
- `azurerm_search_service.main` — S1, 730 hours. Services × replicas × partitions = 1 × 1 × 1.
- `azurerm_cosmosdb_account.main` — 400 RU/s across explicitly provisioned databases and containers for 730 hours.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check model retirement, regional Standard eligibility, actual token counts, caching and any replacement model pricing. Retail rates alone do not establish availability. [`azurerm_cognitive_deployment.gpt4o`](../../terraform/retail-personalization.tf)
- Check semantic ranking, enrichment, image extraction and embedding usage separately. [`azurerm_search_service.main`](../../terraform/retail-personalization.tf)
- Add Cosmos transactional and analytical storage, backup and any zone surcharge. [`azurerm_cosmosdb_account.main`](../../terraform/retail-personalization.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
