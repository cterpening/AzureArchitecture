# Cost estimate for `networking/application-gateway-v2`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.67 | $476.69 | $5,720.28 |
| Including example usage | $16.13 | $490.49 | $5,885.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.appgw`](../../terraform/application-gateway-v2.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_application_gateway.main`](../../terraform/application-gateway-v2.tf) | eastus2 | Capacity · Standard Fixed Cost (1/Hour) · 730 × $0.36 | $8.64 | $262.80 | $3,153.60 |
| [`azurerm_application_gateway.main`](../../terraform/application-gateway-v2.tf) | eastus2 | Capacity · Standard Capacity Units (1/Hour) · 14,600 × $0.0144 | $6.91 | $210.24 | $2,522.88 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_public_ip.appgw` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_application_gateway.main` — Assume 730 total provisioned hours. WAF v2 fixed fee at the regular rate without discounts.
- `azurerm_application_gateway.main` — Gateway count × reserved instances × capacity units per instance × hours = 1 × 2 × 10 × 730 = 14,600 capacity-unit hours.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $15.67 | $476.69 | $5,720.28 |
| M (1×) | $16.13 | $490.49 | $5,885.88 |
| L (4×) | $18.85 | $573.29 | $6,879.48 |
| XL (10×) | $24.29 | $738.89 | $8,866.68 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_subnet_route_table_association.inspected`](../../terraform/inspected-backend.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.appgw`](../../terraform/application-gateway-v2.tf)
- Check WAF policy, rule and request charges by gateway SKU. [`azurerm_web_application_firewall_policy.main`](../../terraform/application-gateway-v2.tf)
- Add hourly capacity above the reserved minimum, CAPTCHA sessions and bandwidth. [`azurerm_application_gateway.main`](../../terraform/application-gateway-v2.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
