# Cost estimate for `ai-ml/basic-foundry-chat`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $2.59 | $78.80 | $945.57 |
| Including example usage | $3.04 | $92.60 | $1,111.17 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_registry.images`](../../terraform/resources.tf) | eastus2 | Capacity · Basic Registry Unit (1/Day) · 30.416667 × $0.1666 | $0.17 | $5.07 | $60.81 |
| [`azurerm_search_service.knowledge`](../../terraform/resources.tf) | eastus2 | Capacity · Basic Unit (1 Hour) · 730 × $0.101 | $2.42 | $73.73 | $884.76 |
| [`azurerm_log_analytics_workspace.logs`](../../terraform/resources.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_container_registry.images` — Registry count of 1 for a full month in the primary region.
- `azurerm_search_service.knowledge` — Basic, 730 hours. Services × replicas × partitions = 1 × 1 × 1.
- `azurerm_log_analytics_workspace.logs` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $2.59 | $78.80 | $945.57 |
| M (1×) | $3.04 | $92.60 | $1,111.17 |
| L (4×) | $5.77 | $175.40 | $2,104.77 |
| XL (10×) | $11.21 | $341.00 | $4,091.97 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_role_assignment.calls`](../../terraform/conversation.tf)
- Obtain the regional Standard GPT-5.1 2025-11-13 rates for uncached input, cached input and output tokens. Global and Data Zone rates have different billing scopes. [`azurerm_cognitive_deployment.model`](../../terraform/resources.tf)
- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.images`](../../terraform/resources.tf)
- Check semantic ranking, enrichment, image extraction and embedding usage separately. [`azurerm_search_service.knowledge`](../../terraform/resources.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.logs`](../../terraform/resources.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
