# Cost estimate for `ai-ml/openai-apim-gateway`

**Partial · Capacity + examples · eastus, eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.58 | $48.03 | $576.41 |
| Including example usage | $2.21 | $67.36 | $808.37 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus, eastus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_key_vault.main`](../../terraform/openai-apim-gateway.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_cognitive_deployment.gpt4`](../../terraform/openai-apim-gateway.tf) | eastus | Example · gpt 4o 1120 Inp regnl Tokens (1K) · 1,000 × $0.00275 | $0.09 | $2.75 | $33.00 |
| [`azurerm_cognitive_deployment.gpt4`](../../terraform/openai-apim-gateway.tf) | eastus | Example · gpt 4o 1120 Outp regnl Tokens (1K) · 250 × $0.011 | $0.09 | $2.75 | $33.00 |
| [`azurerm_api_management.main`](../../terraform/openai-apim-gateway.tf) | eastus2 | Capacity · Developer Unit (1 Hour) · 730 × $0.0658 | $1.58 | $48.03 | $576.41 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_cognitive_deployment.gpt4` — Example for gpt-4o 2024-11-20 at 1,000,000 uncached input tokens per deployment monthly.
- `azurerm_cognitive_deployment.gpt4` — Example for gpt-4o 2024-11-20 at 250,000 output tokens per deployment monthly.
- `azurerm_api_management.main` — Primary API Management capacity at 730 hours per unit.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.monitor_logger`](../../terraform/gateway-monitoring.tf), [`azapi_resource.llm_diagnostic`](../../terraform/gateway-monitoring.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/openai-apim-gateway.tf)
- Check model retirement, regional Standard eligibility, actual token counts, caching and any replacement model pricing. Retail rates alone do not establish availability. [`azurerm_cognitive_deployment.gpt4`](../../terraform/openai-apim-gateway.tf)
- Check regional replicas, workspace and self-hosted gateways, and data transfer. [`azurerm_api_management.main`](../../terraform/openai-apim-gateway.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
