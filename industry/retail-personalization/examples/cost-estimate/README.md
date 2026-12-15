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

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Starter_GPT4oInput` — `Quantity`
- `Starter_GPT4oOutput` — `Quantity`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $8.88 | $270.02 | $3,240.18 |
| M (1×) | $9.47 | $287.94 | $3,455.28 |
| L (4×) | $12.73 | $387.24 | $4,646.88 |
| XL (10×) | $19.26 | $585.84 | $7,030.08 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- GPT-4o 2024-11-20 is legacy. Active offers retire April 14, 2027. Annual figures extrapolate the current rate and exclude migration costs. Verify regional Standard access, actual token counts and cached usage. [`azurerm_cognitive_deployment.gpt4o`](../../terraform/retail-personalization.tf)
- Check semantic ranking, enrichment, image extraction and embedding usage separately. [`azurerm_search_service.main`](../../terraform/retail-personalization.tf)
- Add Cosmos transactional and analytical storage, backup and any zone surcharge. [`azurerm_cosmosdb_account.main`](../../terraform/retail-personalization.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
