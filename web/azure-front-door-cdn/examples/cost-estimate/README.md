# Cost estimate for `web/azure-front-door-cdn`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.15 | $35.00 | $420.00 |
| Including example usage | $1.64 | $49.74 | $596.82 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/azure-front-door-cdn.tf) | Zone 1 | Capacity · Standard Base Fees (1/Month) · 1 × $35.0 | $1.15 | $35.00 | $420.00 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/azure-front-door-cdn.tf) | Zone 1 | Example · Standard Requests (10K) · 10 × $0.009 | $0.002959 | $0.09 | $1.08 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/azure-front-door-cdn.tf) | Zone 1 | Example · Standard Data Transfer In (1 GB) · 1 × $0.02 | $0.000658 | $0.02 | $0.24 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/azure-front-door-cdn.tf) | Zone 1 | Example · Standard Data Transfer Out (1 GB) · 10 × $0.0825 | $0.03 | $0.83 | $9.90 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_cdn_frontdoor_profile.main` — One monthly Standard fee per profile using Zone 1, counted once.
- `azurerm_cdn_frontdoor_profile.main` — Example per profile in Zone 1 assumes 100,000 requests monthly, 1 GB from edge to origin and 10 GB to clients.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Check edge zones, cache hits, origin egress and any unbundled WAF or domain fees. [`azurerm_cdn_frontdoor_profile.main`](../../terraform/azure-front-door-cdn.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
