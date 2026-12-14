# Cost estimate for `networking/front-door-waf`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.57 | $443.15 | $5,317.80 |
| Including example usage | $15.06 | $457.95 | $5,495.34 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door-waf.tf) | Zone 1 | Capacity · Premium Base Fees (1/Month) · 1 × $330.0 | $10.85 | $330.00 | $3,960.00 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door-waf.tf) | Zone 1 | Example · Premium Requests (10K) · 10 × $0.015 | $0.004932 | $0.15 | $1.80 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door-waf.tf) | Zone 1 | Example · Premium Data Transfer In (1 GB) · 1 × $0.02 | $0.000658 | $0.02 | $0.24 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door-waf.tf) | Zone 1 | Example · Premium Data Transfer Out (1 GB) · 10 × $0.0825 | $0.03 | $0.83 | $9.90 |
| [`azurerm_service_plan.main`](../../terraform/front-door-waf.tf) | eastus2 | Capacity · P1 v3 App (1 Hour) · 730 × $0.155 | $3.72 | $113.15 | $1,357.80 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_cdn_frontdoor_profile.main` — One monthly Premium fee per profile using Zone 1, counted once.
- `azurerm_cdn_frontdoor_profile.main` — Example per profile in Zone 1 assumes 100,000 requests monthly, 1 GB from edge to origin and 10 GB to clients.
- `azurerm_service_plan.main` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_FrontDoor` — `DataTransferInGB`, `DataTransferOutGB`, `Requests10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $14.58 | $443.40 | $5,320.79 |
| M (1×) | $15.06 | $457.95 | $5,495.34 |
| L (4×) | $17.88 | $543.73 | $6,524.76 |
| XL (10×) | $23.52 | $715.30 | $8,583.60 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check edge zones, cache hits, origin egress and any unbundled WAF or domain fees. [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door-waf.tf)
- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.main`](../../terraform/front-door-waf.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
