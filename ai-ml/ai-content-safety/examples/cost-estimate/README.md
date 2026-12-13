# Cost estimate for `ai-ml/ai-content-safety`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.24 | $7.30 | $87.60 |
| Including example usage | $0.88 | $26.62 | $319.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_private_endpoint.cs_pe`](../../terraform/ai-content-safety.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.cs_pe`](../../terraform/ai-content-safety.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.cs_pe`](../../terraform/ai-content-safety.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_cognitive_deployment.gpt4o`](../../terraform/ai-content-safety.tf) | eastus2 | Example · gpt 4o 1120 Inp regnl Tokens (1K) · 1,000 × $0.00275 | $0.09 | $2.75 | $33.00 |
| [`azurerm_cognitive_deployment.gpt4o`](../../terraform/ai-content-safety.tf) | eastus2 | Example · gpt 4o 1120 Outp regnl Tokens (1K) · 250 × $0.011 | $0.09 | $2.75 | $33.00 |
| [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_private_endpoint.cs_pe` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.cs_pe` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_cognitive_deployment.gpt4o` — Example for gpt-4o 2024-11-20 at 1,000,000 uncached input tokens per deployment monthly.
- `azurerm_cognitive_deployment.gpt4o` — Example for gpt-4o 2024-11-20 at 250,000 output tokens per deployment monthly.
- `azurerm_log_analytics_workspace.law` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Add Content Safety text and image moderation calls by category. [`azurerm_cognitive_account.content_safety`](../../terraform/ai-content-safety.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.cs_pe`](../../terraform/ai-content-safety.tf)
- Check model retirement, regional Standard eligibility, actual token counts, caching and any replacement model pricing. Retail rates alone do not establish availability. [`azurerm_cognitive_deployment.gpt4o`](../../terraform/ai-content-safety.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf)
- Check table-specific included retention and add chargeable retained GB-months. [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
